extends MeshInstance3D
## The dry face of the glass in the south door. Nothing is drawn on it until
## somebody breathes there.

const Door := preload("res://world/threshold.gd")

func bind(hall) -> void:
	name = "Breath"
	var sheet := QuadMesh.new()
	sheet.size = Door.PANE
	mesh = sheet
	var mat: ShaderMaterial = hall.adopt(ShaderMaterial.new())
	mat.shader = preload("res://world/breath.gdshader")
	for key in ["runs","sky"]: mat.set_shader_parameter(key,Door.PLATES[key])
	material_override = mat
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	layers = hall.LAYER
	position = Door.GLASS+Vector3(0.,0.,.003)
	visible = false

func sync(breath) -> void:
	var left:float = breath.amount() if breath else 0.
	visible = left>.004
	if visible: material_override.set_shader_parameter("breath",Vector3(breath.place.x,breath.place.y,left))
