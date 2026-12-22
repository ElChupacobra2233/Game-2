extends RefCounted
## What the dispatch room is built of. tools/station/room_finishes.py makes the
## sheets and tools/station/room_shell.py every part that is more than a flat
## face. The hall next door has the same paint, the same boards and the same fir.

const Hall := preload("res://world/hall.gd")
const PARTS := preload("res://world/room_shell.glb")
const FRAME := {"surface":preload("res://world/finishes/room_frame.png"),"relief":preload("res://world/finishes/room_frame_relief.png"),"sheet":Vector2(1.6,.4)}
const TILES := {"surface":preload("res://world/finishes/room_tiles.png"),"soaked":preload("res://world/finishes/room_tiles_wear.png"),"sheet":Vector2(.6167,.57)}
const CARPET := {"surface":preload("res://world/finishes/room_carpet.png"),"wear":preload("res://world/finishes/room_carpet_wear.png"),"sheet":Vector2(.52,.52)}
const BLIND := {"surface":preload("res://world/finishes/room_blind.png"),"sheet":Vector2(1.12,.42)}
const HISTORY := preload("res://world/finishes/room_paint.png")

## The finishes, and next to each the mean colour that the light is traced with.
static func stocks(s: Node3D) -> void:
	_lay(s,"plaster",Color("706c52"),"room_shell",Hall.PAINT,{"history":HISTORY,"film":FRAME.surface,"painted":true})
	_lay(s,"panel",Color("61432e"),"room_shell",Hall.BOARDS,{"pin":Vector2(0.,-.84),"boarded":true})
	_lay(s,"fir",Color("3a2516"),"room_fitting",{"surface":Hall.PLANK.surface,"relief":Hall.PLANK.relief,"sheet":Hall.PLANK.sheet})
	_lay(s,"sash",Color("827f6f"),"room_fitting",FRAME,{"enamelled":true})
	_lay(s,"fibre",Color("b2a892"),"room_ceiling",TILES)
	_lay(s,"carpet",Color("534e46"),"room_carpet",CARPET)
	_lay(s,"holland",Color("82775b"),"room_blind",BLIND)
	_lay(s,"marks",Color("706c52"),"room_marks",{"marks":preload("res://world/finishes/room_marks.png")})
	s._finish("saddle","8b8a80",.47,.75)

static func _lay(s: Node3D, key: String, mean: Color, shader: String, sheet: Dictionary, more := {}) -> void:
	var stock: StandardMaterial3D = s._mat[key] if s._mat.has(key) else s._finish(key,"ffffff",.8)
	stock.albedo_texture = Hall._blank()
	stock.albedo_color = mean
	var made := ShaderMaterial.new()
	made.resource_name = key
	made.shader = load("res://world/%s.gdshader"%shader)
	made.set_shader_parameter("grit",Hall.GRIT)
	for part in [sheet,more]:
		for id in part: made.set_shader_parameter(id,part[id])
	s._surface[stock] = made

## Skirting, rails, casings, sashes, blind and ceiling, one mesh for each stock.
static func parts(s: Node3D) -> void:
	var kit := PARTS.instantiate()
	for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		var key := part.name.get_slice("__",1)
		var piece: MeshInstance3D = s._piece(s,part.mesh,Vector3.ZERO,key)
		if key=="marks": piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.free()
