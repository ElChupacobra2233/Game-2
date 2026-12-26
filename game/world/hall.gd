extends RefCounted
## Finishes for the south hall. The light on them was traced through the
## furnished room, one layer per source, so this script only has to say how
## bright each source is now. The old room lights never reach this layer.

const LAYER := 64
## The floor is left out of its own reflection. The glass and the wet sweep
## belong to the room but have to appear in it.
const FLOOR := 128
const MIRRORED := 256
const TRACED := LAYER|FLOOR
const MAPS := {
	"hall_light":preload("res://world/finishes/hall_light.png"),
	"hall_shade":preload("res://world/finishes/hall_shade.png"),
	"hall_field":preload("res://world/finishes/hall_field.png")
}
## Output of each source, in the units of the bake: the glass on a calm night,
## in full rain and under lightning, the lantern, then lamp, tubes and battery.
const GLASS := Vector3(4.4,1.9,15.)
const CAGE := 15.
const ROOM := Vector3(19.,8.,3.7)
## Sheets by stock: the maps, the metres that they cover and where the top left
## corner is pinned. Paint hangs from the ceiling, boards from the dado rail and
## the enamel stands on the floor under the filing cabinet.
const PAINT := {"surface":preload("res://world/finishes/hall_paint.png"),"relief":preload("res://world/finishes/hall_paint_relief.png"),
	"sheet":Vector2(1.875,1.875),"pin":Vector2(0.,-2.85),"stagger":.37}
const BOARDS := {"surface":preload("res://world/finishes/hall_boards.png"),"relief":preload("res://world/finishes/hall_boards_relief.png"),
	"sheet":Vector2(1.28,.86),"pin":Vector2(0.,-.956),"boarded":true}
const PLANK := {"surface":preload("res://world/finishes/hall_boards_rail.png"),"relief":preload("res://world/finishes/hall_boards_rail_relief.png"),
	"sheet":Vector2(1.6,.4),"pin":Vector2.ZERO,"planked":true}
const STEEL := {"surface":preload("res://world/finishes/hall_steel.png"),"relief":preload("res://world/finishes/hall_steel_relief.png"),
	"sheet":Vector2(.76,1.42),"pin":Vector2(.546,-1.42)}
const BRASS := {"surface":preload("res://world/finishes/hall_brass.png"),"relief":preload("res://world/finishes/hall_brass_relief.png")}
const TILE := {"surface":preload("res://world/finishes/hall_tile.png"),"relief":preload("res://world/finishes/hall_tile_relief.png"),"density":.82021}
const LEAF := {"surface":preload("res://world/finishes/hall_door.png"),"relief":preload("res://world/finishes/hall_door_relief.png"),
	"plate":preload("res://world/finishes/hall_kick.png"),"plate_relief":preload("res://world/finishes/hall_kick_relief.png")}
const GRIT := preload("res://world/finishes/hall_paint_grit.png")
const SHEETS := {"hall":PAINT,"plaster":PAINT,"panel":BOARDS,"oak":PLANK,"ink_file_end":STEEL}
## What small parts are made of, for hall_hardware.gdshader. Iron is painted.
const STUFF := {"steel":1,"chrome":1,"pewter":1,"nickel":1,"tinned":1,"rivets":1,"sill":1,"tack":1,"tube_steel":1,
	"strap":2,"trim":2,"oak":2,"varnish":2,"skirting":2,"plank":9,"hook":5,"seal":3,"rubber":3,"hose":3,"bottle":3,
	"paper":4,"ticket":4,"box":4,"khaki":4,"ivory":4,"green":4,"wine":4,"tape":4,"hardboard":4,
	"binder_black":4,"binder_brown":4,"binder_green":4,"brass":5,"casing":6,"filing":7,"satin":8}
## What the dispatch room sends down the hall: the desk lamp, the ceiling
## tubes when the work light is on, or the battery lights in an outage.
const LAMP := Vector3(1.,.87,.68)
const TUBES := Vector3(.80,.95,.78)
const STANDBY := Vector3(1.,.38,.22)
const DAZZLE := .30

var materials: Array[ShaderMaterial] = []
var special := {}
var hardware: ShaderMaterial
var sources := Vector4.ONE	# Glass, lantern, desk lamp and tubes, 1 at their usual strength.
var power := Vector4.ZERO	# Glass, lantern, what of the glass goes round corners, annex.
var office := LAMP
var visitor := 0.
var missed := 0.	# The same on what lies in the water, which gets its light back later.
var _made := {}
var _flooded: Array = []

func adopt(material: ShaderMaterial) -> ShaderMaterial:
	if material in materials: return material
	materials.append(material)
	for key in MAPS: material.set_shader_parameter(key,MAPS[key])
	_dress(material)
	return material

## Hand a sheet to a shader of the hall.
static func lay(material: ShaderMaterial, sheet: Dictionary) -> void:
	material.set_shader_parameter("grit",GRIT)
	for key in sheet: material.set_shader_parameter(key,sheet[key])

static func stuff(stock: StandardMaterial3D) -> float:
	return STUFF.get(stock.resource_name,0)

func small_parts() -> ShaderMaterial:
	if not hardware:
		hardware = ShaderMaterial.new()
		hardware.shader = preload("res://world/hall_hardware.gdshader")
		lay(hardware,STEEL)
		for key in ["surface","relief"]:
			hardware.set_shader_parameter("timber" if key=="surface" else "timber_relief",PLANK[key])
			hardware.set_shader_parameter("brass" if key=="surface" else "brass_relief",BRASS[key])
		adopt(hardware)
	return hardware

## The hall's version of a stock finish. Lamps and lenses light themselves.
func finish(stock: StandardMaterial3D) -> Material:
	if special.has(stock): return special[stock]
	if _made.has(stock): return _made[stock]
	if stock.transparency or stock.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: return stock
	if stock.emission_enabled and not stock.emission_texture: return stock
	var m := ShaderMaterial.new()
	if SHEETS.has(stock.resource_name):
		m.shader = preload("res://world/hall_finish.gdshader")
		lay(m,SHEETS[stock.resource_name])
		m.set_shader_parameter("soaks",float(SHEETS[stock.resource_name] in [PAINT,BOARDS]))
		if stock.resource_name=="ink_file_end":
			m.set_shader_parameter("legend",stock.albedo_texture)
			m.set_shader_parameter("labelled",true)
	elif stock.uv1_triplanar:
		m.shader = preload("res://world/hall_finish.gdshader")
		m.set_shader_parameter("surface",stock.albedo_texture)
		m.set_shader_parameter("sheet",Vector2.ONE/stock.uv1_scale.x)
		m.set_shader_parameter("relief",_blank(Color(.5,.5,.5,1.)))
	else:
		m.shader = preload("res://world/hall_print.gdshader")
		m.set_shader_parameter("ink",stock.albedo_texture if stock.albedo_texture else _blank())
		# Struck, the plate at the entry sinks below the depth from which the door was traced.
		if stock.resource_name=="ink_entry_disk": m.set_shader_parameter("proud",.008)
	m.set_shader_parameter("pigment",Color.WHITE if SHEETS.has(stock.resource_name) else stock.albedo_color)
	m.set_shader_parameter("roughness",stock.roughness)
	m.set_shader_parameter("metallic",stock.metallic)
	_made[stock] = adopt(m)
	return m

## Loose pieces that move on their own keep their node and change finish.
func take(root: Node) -> void:
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.layers==LAYER: continue
		var stock := part.material_override
		if stock is StandardMaterial3D:
			var made := finish(stock)
			if made==stock: continue
			part.material_override = made
			part.layers = LAYER
		elif stock in materials:
			part.layers = LAYER

## Everything that lies in the water, and everything the water has to show.
func flood(root: Node3D, wet: Array, shown: Array) -> Node:
	_flooded = wet
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.material_override in wet: part.layers = FLOOR
	for part: MeshInstance3D in shown: part.layers |= MIRRORED
	var mirror := preload("res://world/hall_mirror.gd").new()
	root.add_child(mirror)
	mirror.bind(wet,LAYER|MIRRORED)
	return mirror

## Storm: rain, flood, lightning and mains. Contact: mass, touch, trace, retreat.
## Late is the share of the glass that is still missing on the wet floor, see threshold.gd.
## Duty is the output of the tubes, and annex the open line room. After a stroke
## the eye is dazzled for a moment and everything in here looks darker.
func drive(storm: Vector4, contact: Vector4, late: float, lamp: bool, duty: float, annex: float, dazzled := 0.) -> void:
	var mains := storm.w>0.
	var dim := 1.-DAZZLE*dazzled
	var room := (LAMP*(ROOM.x if lamp else 0.)+TUBES*ROOM.y*duty+STANDBY*(ROOM.z if duty<=0. else 0.))*dim
	sources = Vector4(1.+(GLASS.y*storm.x+GLASS.z*storm.z)/GLASS.x,float(mains),float(lamp),duty)
	var calm := (GLASS.x+GLASS.y*storm.x)*dim
	var whole := calm+GLASS.z*storm.z
	var next := Vector4(whole,CAGE*dim if mains else 0.,calm/whole,annex*dim)
	if next.is_equal_approx(power) and room.is_equal_approx(office) and is_equal_approx(contact.x,visitor) and is_equal_approx(late,missed): return
	power = next
	office = room
	visitor = contact.x
	missed = late
	for m in materials: _dress(m)

func _dress(material: ShaderMaterial) -> void:
	material.set_shader_parameter("hall_power",power)
	material.set_shader_parameter("hall_office",office)
	material.set_shader_parameter("hall_visitor",missed if material in _flooded else visitor)

static func _blank(tone := Color.WHITE) -> Texture2D:
	var one := Image.create(1,1,false,Image.FORMAT_RGBA8)
	one.fill(tone)
	return ImageTexture.create_from_image(one)
