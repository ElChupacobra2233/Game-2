extends SceneTree
## Export the fixed surfaces of the station, with their finishes, for the
## offline light transport in radiance.py. Writes build/station/radiance.bin.
##
## The room is built from code, so this is the exact geometry that ships.
## Contact decals, halos and the pane itself stay out. The tracer supplies its
## own light sources, and each one keeps a separate layer in the bake.

class Structure extends "res://world/station.gd":
	var pieces: Array = []

	func _batch_static() -> void:
		gather(self)

	func gather(node: Node3D) -> void:
		for child in node.get_children():
			if child is MeshInstance3D and child.mesh and child.is_visible_in_tree():
				if child.name not in ["WiredGlass","Door sweep"]:
					_add(child)
			if child is Node3D: gather(child)

	func _add(item: MeshInstance3D) -> void:
		var mat: Material = item.material_override
		var key := ""
		if mat is StandardMaterial3D:
			if mat.transparency or mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: return
			key = mat.resource_name
		elif mat is Stock:
			key = mat.resource_name
		elif mat is ShaderMaterial:
			key = "shader_"+mat.shader.resource_path.get_file().get_basename()
			if key in ["shader_boot","shader_payroll_glass","shader_claim"]: return
			if key=="shader_hall_coat" and mat.get_shader_parameter("spare"): key = "shader_hall_spare"
		pieces.append([key,item.global_transform,item.mesh])

func _initialize() -> void:
	_dump.call_deferred()

func _dump() -> void:
	var station := Structure.new()
	root.add_child(station)
	# The recorder furnishes itself after the shell has been collected.
	station.gather(station.timeclock)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/station"))
	var out := FileAccess.open("res://../build/station/radiance.bin",FileAccess.WRITE)
	var materials := {}
	var groups := {}
	for piece in station.pieces:
		var key: String = piece[0]
		if not groups.has(key): groups[key] = [PackedVector3Array(),PackedVector3Array()]
		var pose: Transform3D = piece[1]
		var turn := pose.basis.inverse().transposed()
		var mesh: Mesh = piece[2]
		for surface in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var order: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(vertices.size()))
			for i in order:
				groups[key][0].append(pose*vertices[i])
				groups[key][1].append((turn*normals[i]).normalized())
		if not materials.has(key) and station._mat.has(key):
			var m: StandardMaterial3D = station._mat[key]
			materials[key] = {"color":m.albedo_color.to_html(false),"rough":m.roughness,"metal":m.metallic,
				"texture":m.albedo_texture.resource_path if m.albedo_texture else "",
				"emission":m.emission.to_html(false) if m.emission_enabled else "",
				"energy":m.emission_energy_multiplier if m.emission_enabled else 0.}
	out.store_line(JSON.stringify({"materials":materials,"groups":groups.keys(),
		"counts":groups.keys().map(func(k): return groups[k][0].size())}))
	for key in groups:
		out.store_buffer(groups[key][0].to_byte_array())
		out.store_buffer(groups[key][1].to_byte_array())
	out.close()
	print("Exported ",station.pieces.size()," pieces in ",groups.size()," groups")
	quit()
