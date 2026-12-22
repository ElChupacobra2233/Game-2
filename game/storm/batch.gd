extends RefCounted
## Static, vertex-coloured meshes. Each family of props is a single draw call.

var _st := SurfaceTool.new()
var local := Transform3D.IDENTITY

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _point(p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	_st.set_normal(local.basis * n)
	_st.set_color(c)
	_st.set_uv(uv)
	_st.add_vertex(local * p)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color,
		start: float=0., end: float=1., v0: float=0., v1: float=1.) -> void:
	var n := (c - a).cross(b - a).normalized()
	_point(a,n,color,Vector2(start,v0))
	_point(b,n,color,Vector2(end,v0))
	_point(c,n,color,Vector2(end,v1))
	_point(a,n,color,Vector2(start,v0))
	_point(c,n,color,Vector2(end,v1))
	_point(d,n,color,Vector2(start,v1))

func box(pos: Vector3, size: Vector3, color: Color, basis: Basis=Basis.IDENTITY) -> void:
	var x := basis.x * size.x * .5
	var y := basis.y * size.y * .5
	var z := basis.z * size.z * .5
	quad(pos+z-x+y, pos+z+x+y, pos+z+x-y, pos+z-x-y, color)
	quad(pos-z+x+y, pos-z-x+y, pos-z-x-y, pos-z+x-y, color)
	quad(pos+x+z+y, pos+x-z+y, pos+x-z-y, pos+x+z-y, color)
	quad(pos-x-z+y, pos-x+z+y, pos-x+z-y, pos-x-z-y, color)
	quad(pos+y-x-z, pos+y+x-z, pos+y+x+z, pos+y-x+z, color)
	quad(pos-y-x+z, pos-y+x+z, pos-y+x-z, pos-y-x-z, color)

func bar(a: Vector3, b: Vector3, width: float, color: Color, depth := -1.) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < .9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	box((a + b)*.5, Vector3(width, a.distance_to(b), depth if depth > 0. else width),
			color, Basis(x, y, z))

func rod(a: Vector3, b: Vector3, radius: float, color: Color, sides := 8,
		top_radius := -1.) -> void:
	var axis := (b - a).normalized()
	var length := maxf(.0001,a.distance_to(b))
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < .8 else Vector3.FORWARD).normalized()
	var z := x.cross(axis)
	var r := radius if top_radius < 0. else top_radius
	var prev := x
	for i in range(1,sides+1):
		var dir := x * cos(TAU*i/sides) + z * sin(TAU*i/sides)
		# Round stock is smooth along its side and keeps a hard rim at each cap.
		var here := (dir*length+axis*(radius-r)).normalized()
		var there := (prev*length+axis*(radius-r)).normalized()
		_point(b+dir*r,here,color,Vector2(0.,0.))
		_point(b+prev*r,there,color,Vector2(1.,0.))
		_point(a+prev*radius,there,color,Vector2(1.,1.))
		_point(b+dir*r,here,color,Vector2(0.,0.))
		_point(a+prev*radius,there,color,Vector2(1.,1.))
		_point(a+dir*radius,here,color,Vector2(0.,1.))
		_point(a,-axis,color,Vector2.ZERO)
		_point(a+dir*radius,-axis,color,Vector2.ZERO)
		_point(a+prev*radius,-axis,color,Vector2.ZERO)
		_point(b,axis,color,Vector2.ZERO)
		_point(b+prev*r,axis,color,Vector2.ZERO)
		_point(b+dir*r,axis,color,Vector2.ZERO)
		prev = dir

func cable(a: Vector3, b: Vector3, sag: float, width: float, color: Color,
		divisions := 10) -> void:
	var prev := a
	for i in range(1, divisions+1):
		var t := float(i)/divisions
		var p := a.lerp(b,t) - Vector3.UP * sag * 4. * t * (1.-t)
		bar(prev,p,width,color)
		prev = p

func mesh(smooth := false) -> ArrayMesh:
	if smooth:
		_st.generate_normals()
	return _st.commit()
