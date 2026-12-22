extends ShaderMaterial
## A plain finish under the traced light of the dispatch room. It answers to
## the names StandardMaterial3D uses, so the scripts that dim a pilot lamp or
## swap a printed label need not know how the room is lit.

const PLAIN := preload("res://world/room_stock.gdshader")
const PRINT := preload("res://world/room_print.gdshader")
const SHEET := preload("res://world/room_sheet.gdshader")

static var _white: ImageTexture
static var _black: ImageTexture

var albedo_color: Color:
	set(v): set_shader_parameter("pigment",_four(v))
	get: return _colour("pigment")
var albedo_texture: Texture2D:
	set(v): set_shader_parameter("ink",v if v else _dot(true))
	get: return _picture("ink",true)
var emission_enabled: bool:
	set(v): set_shader_parameter("lit",v)
	get: return get_shader_parameter("lit")
var emission: Color:
	set(v): set_shader_parameter("ember",_four(v))
	get: return _colour("ember")
var emission_energy_multiplier: float:
	set(v): set_shader_parameter("energy",v)
	get: return get_shader_parameter("energy")
var emission_operator: BaseMaterial3D.EmissionOperator:
	set(v):
		set_shader_parameter("through",v==BaseMaterial3D.EMISSION_OP_MULTIPLY)
		if not emission_texture: emission_texture = null
	get: return BaseMaterial3D.EMISSION_OP_MULTIPLY if get_shader_parameter("through") else BaseMaterial3D.EMISSION_OP_ADD
var emission_texture: Texture2D:
	set(v): set_shader_parameter("backing",v if v else _dot(get_shader_parameter("through")))
	get: return _picture("backing",get_shader_parameter("through"))
var roughness: float:
	set(v): set_shader_parameter("roughness",v)
	get: return get_shader_parameter("roughness")
var roughness_texture: Texture2D:
	set(v):
		set_shader_parameter("sheen",v)
		set_shader_parameter("worn",v!=null)
	get: return get_shader_parameter("sheen")
var metallic: float:
	set(v): set_shader_parameter("metallic",v)
	get: return get_shader_parameter("metallic")
var metallic_specular: float:
	set(v): set_shader_parameter("specular",v)
	get: return get_shader_parameter("specular")
var vertex_color_use_as_albedo: bool:
	set(v): set_shader_parameter("dyed",v)
	get: return get_shader_parameter("dyed")

var uv1_offset: Vector3:
	set(v): set_shader_parameter("slide",Vector2(v.x,v.y))
	get:
		var at: Vector2 = get_shader_parameter("slide")
		return Vector3(at.x,at.y,0.)

## The same finish as an imported or scripted material. Lamps without a
## surface of their own, glass and painted decals stay what they are.
static func from(source: StandardMaterial3D) -> ShaderMaterial:
	var made: ShaderMaterial = load("res://world/stock.gd").new()
	made.shader = PLAIN
	if source.cull_mode==BaseMaterial3D.CULL_DISABLED:
		made.shader = SHEET
	elif source.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		made.shader = PRINT
	made.resource_name = source.resource_name
	made.next_pass = source.next_pass
	made.render_priority = source.render_priority
	for key in ["albedo_color","albedo_texture","roughness","roughness_texture","metallic","metallic_specular",
			"vertex_color_use_as_albedo","uv1_offset","emission_operator","emission_enabled","emission","emission_texture","emission_energy_multiplier"]:
		made.set(key,source.get(key))
	return made

static func takes(source: Material) -> bool:
	return source is StandardMaterial3D and not source.transparency and source.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED

static func _dot(white: bool) -> ImageTexture:
	if not _white:
		var one := Image.create(1,1,false,Image.FORMAT_RGB8)
		_black = ImageTexture.create_from_image(one)
		one.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(one)
	return _white if white else _black

# A vec4 has to hold a Vector4. A Color in its place is lost by duplicate().
static func _four(c: Color) -> Vector4:
	return Vector4(c.r,c.g,c.b,c.a)

func _colour(key: String) -> Color:
	var held: Variant = get_shader_parameter(key)
	return Color(held.x,held.y,held.z,held.w) if held is Vector4 else Color.WHITE

func _picture(key: String, white: bool) -> Texture2D:
	var held: Texture2D = get_shader_parameter(key)
	return null if held==_dot(white) else held
