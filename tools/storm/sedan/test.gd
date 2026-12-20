extends SceneTree
## From game/ after import, run godot --headless --script ../tools/storm/sedan/test.gd

const FINISHES := ["Paint","Rubber","Chrome","Metal","Glass","Livery","Beacon","Tail","Marker","Headlamp","Plate"]
const TAIL := Vector3(.820,.710,-2.528)
var errors := 0
var checks := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		push_error(message)


func _initialize() -> void:
	var sedan: Node3D = preload("res://storm/sedan/sedan.glb").instantiate()
	var parts := sedan.find_children("*","MeshInstance3D")
	check(parts.size()==1, "Expected one static exterior mesh")
	if parts.size()==1:
		inspect(parts[0])
	sedan.free()
	print("SEDAN QA  %d checks / %d failures" % [checks,errors])
	quit(1 if errors else 0)


func inspect(part: MeshInstance3D) -> void:
	var mesh := part.mesh
	var body := part.get_aabb()
	check(body.position.distance_to(Vector3(-1.1114,0.,-2.66))<.002,"Ground-centered pivot moved")
	check(body.size.distance_to(Vector3(2.2228,1.568,5.32))<.002,"Vehicle envelope changed")
	check(mesh.get_surface_count()==FINISHES.size(),"Material grouping changed")
	var points := {}
	var faces := {}
	var triangles := 0
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		check(mat!=null,"Unassigned material")
		if not mat:
			continue
		var key := mat.resource_name
		check(FINISHES.has(key) and not points.has(key),"Unexpected material "+key)
		var arrays := mesh.surface_get_arrays(i)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		check(positions.size()>0 and tints.size()==positions.size(),"Missing paint values for "+key)
		check(normals.size()==positions.size(),"Missing surface normals for "+key)
		check(indices.size()%3==0,"Incomplete triangles in "+key)
		triangles += indices.size()/3
		points[key]=positions
		faces[key]=indices
		if key!="Headlamp":
			check(mat.vertex_color_use_as_albedo, "Imported material lost its vertex colors: "+key)
		if key=="Tail":
			check(mat.emission_enabled and mat.emission.r>mat.emission.g,"Tail lamp fallback is unlit")
	check(triangles<66000,"Exterior geometry exceeds its triangle budget")
	for side in [-1.,1.]:
		near(points,"Tail",Vector3(side*TAIL.x,TAIL.y,TAIL.z),.061)
		crosses(points,faces,"Marker",Vector3(side*.955,.65,2.25),Vector3.RIGHT*.018)
		crosses(points,faces,"Beacon",Vector3(side*.50,1.515,-.257),Vector3.UP*.06)
		for axle in [-1.474,1.448]:
			near(points,"Rubber",Vector3(side*.845,0.,axle),.018)
			near(points,"Metal",Vector3(side*.97,.343,axle),.045)
	print("SEDAN  %.3f m long, %d materials, %d triangles" % [body.size.z,points.size(),triangles])


func near(points: Dictionary, key: String, location: Vector3, tolerance: float) -> void:
	for p in points.get(key,[]):
		if p.distance_to(location)<tolerance:
			checks += 1
			return
	check(false, "%s missing at %s" % [key,location])


func crosses(points: Dictionary, faces: Dictionary, key: String, center: Vector3, extent: Vector3) -> void:
	# The marker and beacon have broad, flat lens faces with no center vertex.
	var vertices: PackedVector3Array = points.get(key,PackedVector3Array())
	var indices: PackedInt32Array = faces.get(key,PackedInt32Array())
	for i in range(0,indices.size(),3):
		var hit = Geometry3D.segment_intersects_triangle(center+extent,center-extent,
			vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
		if hit!=null:
			checks += 1
			return
	check(false, "%s missing at %s" % [key,center])
