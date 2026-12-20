extends RefCounted
## The desk uses one continuous 2.633 × 1.034 m sheet, including the front
## nosing. The finish reflects the near lamp independently of the key light.
const GRAIN:=preload("res://duty/grain.png")
const SLOPE:=preload("res://duty/planes.png")
const VARNISH:=preload("res://duty/oak.gdshader")

static func replace(part:MeshInstance3D,index:int)->ShaderMaterial:
	var finish:=ShaderMaterial.new()
	finish.resource_name="Oak"
	finish.shader=VARNISH
	finish.set_shader_parameter("timber",GRAIN)
	finish.set_shader_parameter("slope",SLOPE)
	part.set_surface_override_material(index,finish)
	return finish
