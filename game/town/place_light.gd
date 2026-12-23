extends RefCounted
## The traced light of a place, and the finishes that show it.
##
##     var light := PlaceLight.new(self,"res://town/motel")   # in build(), self stands at ORIGIN
##     light.dress(set)                    # hang finishes on a model of tools/kit/shop.py
##     light.level(1,.4)                   # turn a group of lamps up or down
##     light.loose(bottle,1.)              # it stands elsewhere now: light of the volume
##     light.turn_to("b")                  # another state of the place, traced on its own
##     light.close()                       # in leave()
##
## Models and pictures are loaded here and let go again, so a place costs nothing while
## the player is somewhere else.

const SHEETS := {"place_faces":"faces.png","place_marks":"marks.png","place_corners":"corners.exr","place_view":"view.png","place_field":"field.png","place_hue":"hue.png"}
const FINISHES := "res://town/finishes/"
const LAYER := 1024
## A light that casts a live shadow in a place carries this in light_specular.
const SHADOWED := .546875

var folder := ""
var state := ""
var power := Vector4.ONE
var materials: Array[ShaderMaterial] = []
var _place: Node3D
var _numbers: Dictionary = {}
var _pictures := {}
var _shaders := {}
var _shared := {}

func _init(place: Node3D, folder_: String, state_ := "") -> void:
	_place = place
	folder = folder_
	_announce()
	turn_to(state_)
	level_all(power)

## Shader globals that project.godot does not hold yet.
static func _announce() -> void:
	if ProjectSettings.has_setting("shader_globals/place_power") or Engine.has_meta("place_globals"): return
	Engine.set_meta("place_globals",true)
	for name in SHEETS:
		var kind := RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D if name in ["place_field","place_hue"] else RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D
		RenderingServer.global_shader_parameter_add(name,kind,null)
	RenderingServer.global_shader_parameter_add("place_power",RenderingServer.GLOBAL_VAR_TYPE_VEC4,Vector4.ONE)

## Take the light that was traced for a state of the place. "" is the first one.
func turn_to(state_: String) -> void:
	state = state_
	var from := folder+"/light"+("_"+state if state else "")
	if not ResourceLoader.exists(from+"/numbers.gd"):
		push_warning("No light in "+from+": run tools/kit/light.py")
		return
	_numbers = (load(from+"/numbers.gd") as GDScript).get_script_constant_map()
	_pictures.clear()
	for name in SHEETS:
		_pictures[name] = load(from+"/"+SHEETS[name])
		RenderingServer.global_shader_parameter_set(name,_pictures[name])
	for material in materials: _tell(material)

func level(group: int, value: float) -> void:
	power[group] = value
	RenderingServer.global_shader_parameter_set("place_power",power)

func level_all(value: Vector4) -> void:
	power = value
	RenderingServer.global_shader_parameter_set("place_power",power)

## Give every surface under root its finish. What stands still shares materials, a part
## that moves gets its own, so that loose() reaches it alone.
func dress(root: Node3D, name := "set") -> void:
	var finish: Dictionary = (load(folder+"/"+name+".gd") as GDScript).get_script_constant_map().FINISH
	for node: MeshInstance3D in _meshes(root):
		node.layers = LAYER
		var still := String(node.name).begins_with("still")
		var solid := false
		for i in node.mesh.get_surface_count():
			var plain := node.mesh.surface_get_material(i)
			var key := plain.resource_name if plain else ""
			var material := make(key,finish.get(key,{"kind":"part"}),still)
			node.set_surface_override_material(i,material)
			solid = solid or not String(finish.get(key,{}).get("kind","part")) in ["glass","glow"]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _meshes(root: Node) -> Array:
	var all := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D: all.push_front(root)
	return all

## A finish by its entry in the table of the model.
func make(key: String, what: Dictionary, shared := false) -> ShaderMaterial:
	if shared and _shared.has(key): return _shared[key]
	var material := ShaderMaterial.new()
	material.resource_name = key
	match what.get("kind","part"):
		"laid":
			var both: bool = float(what.get("thin",0.))>0. or float(what.get("sheen",0.))>0.
			material.shader = _shader("cloth" if both else "laid")
			var sheet := String(what.sheet)
			if not sheet.begins_with("res://"): sheet = FINISHES+sheet
			material.set_shader_parameter("surface",_load(sheet+".webp"))
			material.set_shader_parameter("relief",_load(sheet+"_relief.webp"))
			material.set_shader_parameter("size",what.size)
			material.set_shader_parameter("tint",_linear(what.tint))
			material.set_shader_parameter("worn_to",_linear(_colour(what.worn)))
			for name in ["rough","wear","wet","spin"]: material.set_shader_parameter(name,what[name])
			material.set_shader_parameter("deep",what.relief)
			material.set_shader_parameter("grain",what.grit)
			material.set_shader_parameter("by_uv",1. if what.by=="uv" else 0.)
			material.set_shader_parameter("place_sheen",what.sheen)
		"print":
			material.shader = _shader("print")
			material.set_shader_parameter("atlas",_load(folder+"/prints.png"))
			material.set_shader_parameter("rough",what.get("rough",1.))
		"glass":
			material.shader = _shader("glass")
			material.set_shader_parameter("tint",what.tint)
			material.set_shader_parameter("rough",what.rough)
			material.set_shader_parameter("haze",what.haze)
		"glow":
			material.shader = _shader("glow")
			material.set_shader_parameter("colour",_linear(what.colour)*float(what.power))
			material.set_shader_parameter("group",int(what.group))
		_:
			material.shader = _shader("parts")
			material.set_shader_parameter("patina",_load(FINISHES+"patina.png"))
	if material.shader!=_shader("glass") and material.shader!=_shader("glow"):
		material.set_shader_parameter("grit",_load(FINISHES+"grit.png"))
	_tell(material)
	materials.append(material)
	if shared: _shared[key] = material
	return material

## How far a moving part has left the place where it was traced: 0 stands there, 1 away.
func loose(node: Node3D, amount: float) -> void:
	for mesh: MeshInstance3D in _meshes(node):
		for i in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			if material: material.set_shader_parameter("place_loose",amount)

func close() -> void:
	for name in SHEETS: RenderingServer.global_shader_parameter_set(name,null)
	materials.clear()
	_pictures.clear()
	_shaders.clear()
	_shared.clear()

func _shader(kind: String) -> Shader:
	if not _shaders.has(kind): _shaders[kind] = load("res://town/place_"+kind+".gdshader")
	return _shaders[kind]

func _load(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		push_warning("Missing sheet "+path)
		return null
	return load(path)

## The numbers of the light in the order that place_light.gdshaderinc reads.
func _tell(material: ShaderMaterial) -> void:
	if _numbers.is_empty(): return
	var n := _numbers
	var at := _place.global_position if _place.is_inside_tree() else _place.position
	var lamps: Array = n.LAMPS
	var plan := [Vector4(at.x,at.y,at.z,0.),_v(n.LOW,lamps.size()/3),_v(n.SPAN,n.CELLS.x),n.FACES,n.FIELD,n.PICTURE,_v(n.EYE),_v(n.ROOM_LOW),_v(n.ROOM_HIGH),n.DUE,n.LEAN_X,n.LEAN_Y,n.LEAN_Z]
	material.set_shader_parameter("place_plan",PackedVector4Array(plan))
	var all := PackedVector4Array(lamps)
	all.resize(24)
	material.set_shader_parameter("place_lamps",all)

static func _v(v: Vector3, w := 0.) -> Vector4:
	return Vector4(v.x,v.y,v.z,w)

static func _colour(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r,c.g,c.b)

static func _linear(v: Vector3) -> Vector3:
	var c := Color(v.x,v.y,v.z).srgb_to_linear()
	return Vector3(c.r,c.g,c.b)
