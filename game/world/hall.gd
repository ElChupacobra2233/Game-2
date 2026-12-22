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
const GLASS := Vector3(2.5,1.1,20.)
const CAGE := 15.
const ROOM := Vector3(19.,8.,7.)
const MOTTLE := preload("res://world/finishes/paint.png")
## Drawn contact shadows. The traced light already contains the real ones.
const PAINTED := ["ink_contact","ink_bar"]
## What the dispatch room sends down the hall: the desk lamp, the ceiling
## tubes when the work light is on, or the battery lights in an outage.
const LAMP := Vector3(1.,.87,.68)
const TUBES := Vector3(.80,.95,.78)
const STANDBY := Vector3(1.,.21,.09)

var materials: Array[ShaderMaterial] = []
var special := {}
var hardware: ShaderMaterial
var power := Vector4.ZERO
var office := LAMP
var visitor := 0.
var _made := {}

func adopt(material: ShaderMaterial) -> ShaderMaterial:
	if material in materials: return material
	materials.append(material)
	for key in MAPS: material.set_shader_parameter(key,MAPS[key])
	_dress(material)
	return material

func small_parts() -> ShaderMaterial:
	if not hardware:
		hardware = ShaderMaterial.new()
		hardware.shader = preload("res://world/hall_hardware.gdshader")
		hardware.set_shader_parameter("mottle",MOTTLE)
		hardware.set_shader_parameter("surface",MOTTLE)
		adopt(hardware)
	return hardware

## The hall's version of a stock finish. Lamps and lenses light themselves.
func finish(stock: StandardMaterial3D) -> Material:
	if special.has(stock): return special[stock]
	if _made.has(stock): return _made[stock]
	if stock.transparency or stock.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED: return stock
	if stock.emission_enabled and not stock.emission_texture: return stock
	var m := ShaderMaterial.new()
	if stock.uv1_triplanar:
		m.shader = preload("res://world/hall_finish.gdshader")
		m.set_shader_parameter("surface",stock.albedo_texture)
		m.set_shader_parameter("density",stock.uv1_scale.x)
		m.set_shader_parameter("rough_map",stock.resource_name in ["hall","plaster","panel","transom"])
		m.set_shader_parameter("relief",.0028 if stock.resource_name=="acoustic" else .0015)
	else:
		m.shader = preload("res://world/hall_print.gdshader")
		m.set_shader_parameter("ink",stock.albedo_texture if stock.albedo_texture else _blank())
	m.set_shader_parameter("pigment",stock.albedo_color)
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

## Only the torch lights these layers directly.
static func keep_out(root: Node) -> void:
	for light: Light3D in root.find_children("*","Light3D",true,false):
		light.light_cull_mask &= ~TRACED

## Everything that lies in the water, and everything the water has to show.
func flood(root: Node3D, wet: Array, shown: Array) -> Node:
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.material_override in wet: part.layers = FLOOR
	for part: MeshInstance3D in shown: part.layers |= MIRRORED
	var mirror := preload("res://world/hall_mirror.gd").new()
	root.add_child(mirror)
	mirror.bind(wet,LAYER|MIRRORED)
	return mirror

## Storm: rain, flood, lightning and mains. Contact: mass, touch, trace, retreat.
## Duty is the output of the tubes, and annex the open line room.
func drive(storm: Vector4, contact: Vector4, lamp: bool, duty: float, annex: float) -> void:
	var mains := storm.w>0.
	var room := LAMP*(ROOM.x if lamp and mains else 0.)+TUBES*ROOM.y*duty+STANDBY*(ROOM.z if duty<=0. else 0.)
	var next := Vector4(GLASS.x+GLASS.y*storm.x+GLASS.z*storm.z,CAGE if mains else 0.,1.,annex)
	if next.is_equal_approx(power) and room.is_equal_approx(office) and is_equal_approx(contact.x,visitor): return
	power = next
	office = room
	visitor = contact.x
	for m in materials: _dress(m)

func _dress(material: ShaderMaterial) -> void:
	material.set_shader_parameter("hall_power",power)
	material.set_shader_parameter("hall_office",office)
	material.set_shader_parameter("hall_visitor",visitor)

static func _blank() -> Texture2D:
	var one := Image.create(1,1,false,Image.FORMAT_RGB8)
	one.fill(Color.WHITE)
	return ImageTexture.create_from_image(one)
