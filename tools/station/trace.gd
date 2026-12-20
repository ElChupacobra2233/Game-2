extends SceneTree
## Offline export of structural volumes for the ambient occlusion pass.

class Structure extends "res://world/station.gd":
	var occupied: Array = []
	func _batch_static() -> void:
		_export(self)

	func _export(node: Node3D) -> void:
		for child in node.get_children():
			if child.has_meta("movable"):
				continue
			if child is MeshInstance3D:
				if child.mesh is QuadMesh:
					continue
				var bounds: AABB = child.global_transform * child.mesh.get_aabb()
				if bounds.size.length() < .07:
					continue
				occupied.append([bounds.position.x,bounds.position.y,bounds.position.z,bounds.end.x,bounds.end.y,bounds.end.z])
			elif child is Node3D:
				_export(child)

func _initialize() -> void:
	call_deferred("_dump")

func _dump() -> void:
	var shell := Structure.new()
	root.add_child(shell)
	var path := ProjectSettings.globalize_path("res://../build/station")
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path + "/volumes.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(shell.occupied))
	print(shell.occupied.size()," volumes exported")
	quit()
