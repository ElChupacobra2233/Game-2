extends SceneTree
## From game/ after import, run godot --headless --script ../tools/storm/sedan/test.gd

const FINISHES := ["Body","Glass","Tail","Marker","Headlamp","Beacon"]
const TAIL := Vector3(.820,.710,-2.528)
var errors := 0
var checks := 0
var sheet: Image


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		push_error(message)


func _initialize() -> void:
	var sedan: Node3D = preload("res://storm/sedan/sedan.glb").instantiate()
	sheet = Image.load_from_file(ProjectSettings.globalize_path("res://storm/car_sheet.png"))
	# storm/county.gdshader knows a lens from the paint by its place in this list.
	check(preload("res://storm/county.gd").SURFACES==FINISHES,"The finishes changed places")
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
	check(body.position.distance_to(Vector3(-1.1450,-.0025,-2.6249))<.002,"Ground-centered pivot moved")
	check(body.size.distance_to(Vector3(2.2900,1.5625,5.3849))<.002,"Vehicle envelope changed")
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
		# The shaders read what a surface is and which lamps it sees from here.
		check(arrays[Mesh.ARRAY_TEX_UV2]!=null and arrays[Mesh.ARRAY_TEX_UV2].size()==positions.size()
			and arrays[Mesh.ARRAY_CUSTOM0]!=null, "Imported surface lost its lamps: "+key)
		if key=="Tail":
			check(pressed(arrays[Mesh.ARRAY_TEX_UV]),"Tail lamp lens lost its ribs on the sheet")
	check(triangles<40000,"Exterior geometry exceeds its triangle budget")
	for side in [-1.,1.]:
		near(points,"Tail",Vector3(side*TAIL.x,TAIL.y,TAIL.z),.061)
		crosses(points,faces,"Marker",Vector3(side*.955,.65,2.25),Vector3.RIGHT*.018)
		crosses(points,faces,"Beacon",Vector3(side*.50,1.515,-.257),Vector3.UP*.06)
		for axle in [-1.474,1.448]:
			crosses(points,faces,"Body",Vector3(side*.845,0.,axle),Vector3.UP*.018)
			near(points,"Body",Vector3(side*.97,.343,axle),.045)
	print("SEDAN  %.3f m long, %d materials, %d triangles" % [body.size.z,points.size(),triangles])


func pressed(places: PackedVector2Array) -> bool:
	var low := 1.
	var high := 0.
	for uv in places:
		var cell := sheet.get_pixelv(Vector2i((uv*Vector2(sheet.get_size())).clamp(Vector2.ZERO,Vector2(sheet.get_size())-Vector2.ONE))).r
		low = minf(low,cell)
		high = maxf(high,cell)
	return high-low>.25


func near(points: Dictionary, key: String, location: Vector3, tolerance: float) -> void:
	for p in points.get(key,[]):
		if p.distance_to(location)<tolerance:
			checks += 1
			return
	check(false, "%s missing at %s" % [key,location])


func crosses(points: Dictionary, faces: Dictionary, key: String, center: Vector3, extent: Vector3) -> void:
	# Lenses and the foot of a tyre are broad faces with no center vertex.
	var vertices: PackedVector3Array = points.get(key,PackedVector3Array())
	var indices: PackedInt32Array = faces.get(key,PackedInt32Array())
	for i in range(0,indices.size(),3):
		var hit = Geometry3D.segment_intersects_triangle(center+extent,center-extent,
			vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
		if hit!=null:
			checks += 1
			return
	check(false, "%s missing at %s" % [key,center])
