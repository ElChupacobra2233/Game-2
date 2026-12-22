extends SceneTree
## Export the furnished line room, with its finishes, for the offline light
## transport in wing_light.py. Writes build/station/wing.bin.
##
## The room is built by its own script and stopped before its parts are merged
## by finish. The board and the spillway console are set in their places.

const Stock := preload("res://world/stock.gd")

class Board extends "res://world/patch_board.gd":
	func _live() -> void:
		pass

	func _light_up() -> void:
		pass

	func _batch_static() -> void:
		pass

	func sync(_paths: Array) -> void:
		pass

class Room extends "res://world/line_room.gd":
	func _batch_static() -> void:
		pass

	func _open() -> void:
		pass

	func _board() -> BOARD:
		return Board.new()

## Glass and lamps that the tracer supplies by itself, and lettering in the air.
const LAMPS := ["tube","lamp","lens","flies","cobweb","power_tool","backup"]
const CONSOLE := Vector3(2.18,0.,4.52)

var groups := {}
var stock := {}

func _initialize() -> void:
	_dump.call_deferred()

func _add(key: String, pose: Transform3D, mesh: Mesh, surface: int) -> void:
	if not groups.has(key): groups[key] = [PackedVector3Array(),PackedVector3Array()]
	var turn := pose.basis.inverse().transposed()
	var data := mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(vertices.size()))
	for i in order:
		groups[key][0].append(pose*vertices[i])
		groups[key][1].append((turn*normals[i]).normalized())

func _describe(key: String, m: Material) -> void:
	if stock.has(key) or not (m is StandardMaterial3D or m is Stock): return
	stock[key] = {"color":m.albedo_color.to_html(false),"rough":m.roughness,"metal":m.metallic,
		"texture":m.albedo_texture.resource_path if m.albedo_texture else "",
		"emission":m.emission.to_html(false) if m.emission_enabled else "",
		"energy":m.emission_energy_multiplier if m.emission_enabled else 0.}

func _dump() -> void:
	var wing := Room.new()
	root.add_child(wing)
	for item in wing.find_children("*","MeshInstance3D",true,false):
		if not item.mesh or not item.is_visible_in_tree() or item.layers!=wing.LAYER: continue
		var mat: Material = item.material_override
		if mat is StandardMaterial3D and (mat.transparency or mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED): continue
		var key: String = mat.resource_name
		if key in LAMPS: continue
		for surface in item.mesh.get_surface_count(): _add(key,item.global_transform,item.mesh,surface)
		_describe(key,mat)
	var console: Node3D = load("res://desk/spillway.glb").instantiate()
	root.add_child(console)
	console.position = CONSOLE
	for item in console.find_children("*","MeshInstance3D",true,false):
		for surface in item.mesh.get_surface_count():
			_add("console_"+item.mesh.surface_get_material(surface).resource_name,item.global_transform,item.mesh,surface)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/station"))
	var out := FileAccess.open("res://../build/station/wing.bin",FileAccess.WRITE)
	out.store_line(JSON.stringify({"materials":stock,"groups":groups.keys(),
		"counts":groups.keys().map(func(k): return groups[k][0].size())}))
	for key in groups:
		out.store_buffer(groups[key][0].to_byte_array())
		out.store_buffer(groups[key][1].to_byte_array())
	out.close()
	var triangles := 0
	for key in groups: triangles += groups[key][0].size()/3
	print("Exported ",groups.size()," groups, ",triangles," triangles")
	quit()
