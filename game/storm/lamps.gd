extends RefCounted
## The glass under the lamps of the lot: a fluted bowl on the old post by the
## road, dropped dishes on the others. storm/night_lens.gdshader lights them
## from the arc tube inside.

# Radius and drop of the bowl, from the shade down.
const BOWL := [Vector2(.268,.012),Vector2(.286,-.030),Vector2(.283,-.072),Vector2(.262,-.114),Vector2(.218,-.151),Vector2(.152,-.177),Vector2(.074,-.189),Vector2(0.,-.192)]
# Share of the rim and drop of a dish.
const DISH := [Vector2(1.,.052),Vector2(1.,.018),Vector2(.955,-.026),Vector2(.845,-.058),Vector2(.64,-.079),Vector2(.34,-.089),Vector2(0.,-.091)]
const RIM := Vector2(.180,.275)

static func glass(world: Node3D, at: Vector3, light: Vector3, turn: float, bowl: bool) -> void:
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://storm/night_lens.gdshader")
	finish.set_shader_parameter("light",light)
	finish.set_shader_parameter("arc",Vector3(0.,-.045,0.) if bowl else Vector3(0.,.012,0.))
	finish.set_shader_parameter("ribs",44. if bowl else 0.)
	var lens: MeshInstance3D = world._add(_turned(bowl),"Refractor",finish,at)
	lens.rotation.y = turn
	# What the rain leaves of it in the air.
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://storm/night_halo.gdshader")
	mist.set_shader_parameter("light",light*.021)
	mist.render_priority = -2
	var card := QuadMesh.new()
	card.size = Vector2.ONE*(5.2 if bowl else 2.9)
	world._add(card,"Lamp mist",mist,at-Vector3.UP*(.11 if bowl else .03))

static func _turned(bowl: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := BOWL if bowl else DISH
	var sides := 36
	for j in rows.size():
		for i in sides+1:
			var a := TAU*i/sides
			var way := Vector2(cos(a),sin(a))
			# A dish is a rounded oblong, not an ellipse.
			var rim := Vector2.ONE if bowl else RIM*pow(pow(absf(way.x),4.)+pow(absf(way.y),4.),-.25)
			var r: float = rows[j].x
			tool.set_uv(Vector2(float(i)/sides,float(j)/(rows.size()-1)))
			tool.add_vertex(Vector3(way.x*rim.x*r,rows[j].y,way.y*rim.y*r))
	for j in rows.size()-1:
		for i in sides:
			var k := j*(sides+1)+i
			for n: int in [k,k+sides+2,k+1,k,k+sides+1,k+sides+2]: tool.add_index(n)
	tool.generate_normals()
	return tool.commit()
