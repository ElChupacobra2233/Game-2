extends SceneTree
## Topology and mesh counts at full detail, independent of the renderer.
## Run with godot --headless --path game --script ../tools/station/geometry.gd

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		_failures += 1

func _measure(label: String, branch: Node3D) -> void:
	var triangles := 0
	var vertices := 0
	var surfaces := 0
	var has_enamel := false
	var has_unpainted := false
	for instance: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
		if not instance.is_visible_in_tree():
			continue
		var mesh := instance.mesh
		_check(mesh!=null,"Missing mesh in "+label)
		if mesh==null:
			continue
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var count: int = arrays[Mesh.ARRAY_VERTEX].size()
			var indexed: int = arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else 0
			triangles += (indexed if indexed>0 else count)/3
			vertices += count
			surfaces += 1
			var material := instance.get_active_material(s)
			if material is ShaderMaterial and material.shader.resource_path.ends_with("hardware.gdshader"):
				for id in [Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
					_check(arrays[id]!=null and arrays[id].size()==count,"Hardware lacks per-vertex paint.")
				var scales: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
				var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in range(0,faces.size(),3):
					var density := scales[faces[i]].x
					if density<0. or density!=scales[faces[i+1]].x or density!=scales[faces[i+2]].x:
						_check(false,"A triangle crosses a material boundary.")
						break
					has_enamel = has_enamel or density>0.
					has_unpainted = has_unpainted or density==0.
	_check(has_enamel and has_unpainted,"Missing finish class in "+label)
	print(label,": ",triangles," triangles, ",vertices," vertices, ",surfaces," drawable surfaces")

func _verify_chamfer(size: Vector3, mesh: ArrayMesh) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_check(mesh.get_aabb().size.is_equal_approx(size),"Chamfer changed the specified size.")
	_check(positions.size()==24 and normals.size()==24,"A corner should have three face normals.")
	var edges := {}
	for i in range(0,indices.size(),3):
		var a := positions[indices[i]]
		var b := positions[indices[i+1]]
		var c := positions[indices[i+2]]
		_check((b-a).cross(c-a).dot(a)<0.,"Chamfer has a reversed or collapsed face.")
		for k in 3:
			var start := indices[i+k]
			var end := indices[i+(k+1)%3]
			var key := Vector2i(start,end)
			_check(not edges.has(key),"Overlapping chamfer edges.")
			edges[key] = true
	for edge in edges:
		_check(edges.has(Vector2i(edge.y,edge.x)),"Chamfer has a hole.")

func _run() -> void:
	var room = load("res://world/station.gd").new()
	root.add_child(room)
	_measure("Station",room)
	room.sync({"campaign":true,"chapter":2,"patch":[0,0,0,0,0,0]})
	_measure("Annex",room.service)
	for size in room._bevels:
		_verify_chamfer(size,room._bevels[size])
	print("Checked ",room._bevels.size()," component sizes. Total failures: ",_failures)
	quit(1 if _failures else 0)
