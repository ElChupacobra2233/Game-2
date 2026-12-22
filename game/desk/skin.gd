extends RefCounted
## What every pose of the operator's hands shares: two sheets, painted on the
## hand at rest by tools/desk/skin_paint.py, and the places of its joints.
const TONE := preload("res://desk/skin_tone.png")
const RELIEF := preload("res://desk/skin_relief.png")
const JOINTS := preload("res://desk/skin_joints.gd")

static func finish(shader: Shader, key: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("skin_tone",TONE)
	mat.set_shader_parameter("skin_relief",RELIEF)
	mat.set_shader_parameter("nail",key=="Nail")
	return mat

## Tell a finish where the joints lie in the pose of a mesh.
static func hinge(mat: ShaderMaterial, pose: String) -> void:
	mat.set_shader_parameter("pivots",JOINTS.PIVOTS[pose])
	mat.set_shader_parameter("hinges",JOINTS.HINGES[pose])

## The skin of another pose, for a rig that is already dressed.
static func shape(model: PackedScene) -> Mesh:
	var pose := model.instantiate()
	var mesh: Mesh = pose.get_node("Grip").mesh
	pose.free()
	return mesh
