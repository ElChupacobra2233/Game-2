extends SceneTree
## Export the furnished dispatch room, with its finishes, for the offline
## light transport in office_light.py. Writes build/station/office.bin.
##
## The shell comes from the same collector as the south hall, before its parts
## are merged by finish. Everything on and around the desk is taken from the
## running game at the start of a shift, in its resting pose.

const Structure := preload("res://../tools/station/radiance.gd").Structure
const Stock := preload("res://world/stock.gd")
const SKIP := ["WiredGlass","Door sweep","BulbScatter","ScarletContact","IvoryContact","North glass","West glass"]
## Sheets that lie a millimetre in front of a wall and would shade it.
const SKIP_FINISH := ["marks"]
## Moving parts that must not leave a permanent shadow in the light.
const MOVING := ["Pencil"]

var groups := {}
var stock := {}

func _initialize() -> void:
	_dump.call_deferred()

func _add(key: String, pose: Transform3D, mesh: Mesh, surface: int) -> void:
	var turn := pose.basis.inverse().transposed()
	var data := mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(vertices.size()))
	# The furniture is one mesh of many stocks. Each vertex names its own.
	key = key.replace("shader_room_set","works")
	var stocks: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2] if key.ends_with("works") else PackedVector2Array()
	for i in order:
		var group := key if stocks.is_empty() else key+"_"+str(int(stocks[i].x+.5))
		if not groups.has(group): groups[group] = [PackedVector3Array(),PackedVector3Array()]
		groups[group][0].append(pose*vertices[i])
		groups[group][1].append((turn*normals[i]).normalized())

func _describe(key: String, m: Material) -> void:
	if stock.has(key) or not (m is StandardMaterial3D or m is Stock): return
	stock[key] = {"color":m.albedo_color.to_html(false),"rough":m.roughness,"metal":m.metallic,
		"texture":m.albedo_texture.resource_path if m.albedo_texture else "",
		"emission":m.emission.to_html(false) if m.emission_enabled else "",
		"energy":m.emission_energy_multiplier if m.emission_enabled else 0.}

func _dump() -> void:
	var shell: Node3D = Structure.new()
	root.add_child(shell)
	for piece in shell.pieces:
		if piece[0] in SKIP_FINISH: continue
		var mesh: Mesh = piece[2]
		for surface in mesh.get_surface_count(): _add(piece[0],piece[1],mesh,surface)
		if shell._mat.has(piece[0]): _describe(piece[0],shell._mat[piece[0]])
	var game: Node = load("res://main.tscn").instantiate()
	game.record.directory = "user://qa-captures"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.erase("auto")
	game.record.erase("settings")
	root.add_child(game)
	for i in 4: await process_frame
	game.begin()
	for i in 4: await process_frame
	for item in game.world.find_children("*","MeshInstance3D",true,false):
		if not item.is_visible_in_tree() or not item.mesh or not item.layers&(1|8|32): continue
		if game.storm.is_ancestor_of(item) or String(item.name) in SKIP or String(item.name) in MOVING: continue
		var chair: bool = game.station.operator_chair.is_ancestor_of(item)
		if game.station.is_ancestor_of(item) and not chair: continue
		for surface in item.mesh.get_surface_count():
			var finish: Material = item.mesh.surface_get_material(surface)
			var shown: Material = item.get_active_material(surface)
			if shown is StandardMaterial3D and (shown.transparency or shown.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED): continue
			var key := finish.resource_name if finish and finish.resource_name!="" else ""
			if key=="" and shown is Stock: key = "plain_"+String(item.name)
			if key=="" and shown is ShaderMaterial: key = "shader_"+shown.shader.resource_path.get_file().get_basename()
			if key=="" and shown is StandardMaterial3D: key = "plain_"+String(item.name)
			if key.begins_with("shader_") and key.trim_prefix("shader_") in ["coffee","corona","lead_contact","dial_glass","level_glass","kit_window","kit_door","carafe"]: continue
			if chair: key = "chair_"+key
			elif item.layers&8: key = "cart_"+key
			else: key = "desk_"+key
			_add(key,item.global_transform,item.mesh,surface)
			_describe(key,finish if finish else shown)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/station"))
	var out := FileAccess.open("res://../build/station/office.bin",FileAccess.WRITE)
	out.store_line(JSON.stringify({"materials":stock,"groups":groups.keys(),
		"counts":groups.keys().map(func(k): return groups[k][0].size())}))
	for key in groups:
		out.store_buffer(groups[key][0].to_byte_array())
		out.store_buffer(groups[key][1].to_byte_array())
	out.close()
	print("Exported ",groups.size()," groups")
	quit()
