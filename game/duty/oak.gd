extends RefCounted
## The desk uses one continuous 2.633 × 1.034 m sheet, including the front
## nosing. Its light is traced, like the rest of the room.
const GRAIN:=preload("res://duty/grain.png")
const SLOPE:=preload("res://duty/planes.png")
const BOARD:=preload("res://duty/board.png")
const VARNISH:=preload("res://duty/oak.gdshader")

static func replace(part:MeshInstance3D,index:int)->ShaderMaterial:
	var finish:=ShaderMaterial.new()
	finish.resource_name="Oak"
	finish.shader=VARNISH
	finish.set_shader_parameter("timber",GRAIN)
	finish.set_shader_parameter("slope",SLOPE)
	finish.set_shader_parameter("board",BOARD)
	finish.set_shader_parameter("touch",preload("res://desk/touch.png"))
	part.set_surface_override_material(index,finish)
	return finish
