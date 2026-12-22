extends RefCounted
## Furniture and equipment along the walls of the dispatch room, modelled and
## aged by tools/station/room_set.py. Everything hard is one stock, works, and
## everything of board, paper or cloth another, prints. So a wall of cabinets
## costs two meshes once the room is furnished, and two for each part that moves.

const KIT := "res://world/room_set.glb"
const FINISHES := "res://world/finishes/"
const SHADERS := {"works":"res://world/room_set.gdshader","prints":"res://world/room_papers.gdshader"}
const SHEETS := {"works":{"steel":"hall_steel","steel_relief":"hall_steel_relief","plated":"hall_brass","plated_relief":"hall_brass_relief",
		"timber":"hall_boards_rail","timber_relief":"hall_boards_rail_relief","grit":"hall_paint_grit"},"prints":{"surface":"room_set"}}
static var _made := {}
var _parts := {}

## The two finishes. The stand of the video return, which keeps a layer of its
## own, asks for them directly.
static func finish(key: String) -> ShaderMaterial:
	if not _made.has(key):
		var made := ShaderMaterial.new()
		made.resource_name = key
		made.shader = load(SHADERS[key])
		for map in SHEETS[key]: made.set_shader_parameter(map,load(FINISHES+SHEETS[key][map]+".png"))
		_made[key] = made
	return _made[key]

func stocks(s) -> void:
	for key in SHADERS:
		var stock: StandardMaterial3D = s._finish(key,"ffffff",.6)
		stock.albedo_texture = load(FINISHES+("hall_steel" if key=="works" else "room_set")+".png")
		s._surface[stock] = finish(key)

## Put a modelled fixture at the origin of its parent. A sheet with a texture
## of its own is left to whoever knows that texture.
func place(s, parent: Node3D, title: String) -> void:
	for part in kit(title):
		if part[0]!="sheet": s._piece(parent,part[1],Vector3.ZERO,part[0])

func shape(title: String, stock := "sheet") -> Mesh:
	for part in kit(title):
		if part[0]==stock: return part[1]
	return null

func kit(title: String) -> Array:
	if _parts.is_empty():
		var set_: Node = load(KIT).instantiate()
		for part: MeshInstance3D in set_.find_children("*","MeshInstance3D",true,false):
			var label := part.name.split("__")
			_parts.get_or_add(label[0],[]).append([label[1],part.mesh])
		set_.free()
	return _parts[title]
