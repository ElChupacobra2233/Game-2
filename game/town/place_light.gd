extends RefCounted
## The traced light of a place, and the finishes that show it.
##
##     var light := PlaceLight.new(self,"res://town/motel")   # in build(). Any Node3D whose
##                                         # numbers the model has; it may stand turned
##     light.dress(set)                    # hang finishes on a model of tools/kit/shop.py
##     light.level(1,.4)                   # turn a group of lamps up or down
##     light.loose(bottle,1.)              # it stands elsewhere now: light of the volume
##     light.turn_to("b",set)              # another state of the place, traced on its own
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
var prints := ""	# The papers and labels of the place, if they do not lie beside the model as prints.png.
var state := ""
var power := Vector4.ONE
var materials: Array[ShaderMaterial] = []
var _place: Node3D
var _numbers: Dictionary = {}
var _states := {}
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

## Have the light of a state at hand, so that turn_to() does not stop the picture.
func ready(state_: String) -> bool:
	if _states.has(state_): return true
	var from := folder+"/light"+("_"+state_ if state_ else "")
	if not ResourceLoader.exists(from+"/numbers.gd"):
		push_warning("No light in "+from+": run tools/kit/light.py")
		return false
	var it := {"numbers":(load(from+"/numbers.gd") as GDScript).get_script_constant_map()}
	for name in SHEETS: it[name] = load(from+"/"+SHEETS[name])
	_states[state_] = it
	return true

## Take the light that was traced for a state of the place. "" is the first one. With the
## model it also shows what stands there in this state and hides the rest.
func turn_to(state_: String, model: Node3D = null) -> void:
	if not ready(state_): return
	state = state_
	_numbers = _states[state].numbers
	for name in SHEETS: RenderingServer.global_shader_parameter_set(name,_states[state][name])
	for material in materials: _tell(material)
	if model:
		for node in model.find_children("still_*","Node3D",true,false): node.visible = state in String(node.name).trim_prefix("still_").split("_")

func level(group: int, value: float) -> void:
	power[group] = value
	RenderingServer.global_shader_parameter_set("place_power",power)

func level_all(value: Vector4) -> void:
	power = value
	RenderingServer.global_shader_parameter_set("place_power",power)

## Give every surface under root its finish. What stands still shares materials, a part
## that moves gets its own, so that loose() reaches it alone. Name is the table that lies
## beside the model, or the path of one from somewhere else.
func dress(root: Node3D, name := "set") -> void:
	var table := name if name.begins_with("res://") else folder+"/"+name+".gd"
	var told := (load(table) as GDScript).get_script_constant_map()
	var finish: Dictionary = told.FINISH
	if name=="set" and told.has("MODEL"):
		for state_ in _states:
			if _states[state_].numbers.get("MODEL",told.MODEL)!=told.MODEL:
				push_warning("The light \""+state_+"\" in "+folder+" was traced for another model: run tools/kit/light.py")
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
			material.set_shader_parameter("worn_to",-Vector3.ONE if String(what.worn)=="base" else _linear(_colour(what.worn)))
			for name in ["rough","wear","wet","spin"]: material.set_shader_parameter(name,what[name])
			material.set_shader_parameter("deep",what.relief)
			material.set_shader_parameter("grain",what.grit)
			material.set_shader_parameter("by_uv",1. if what.by=="uv" else 0.)
			material.set_shader_parameter("place_sheen",what.sheen)
		"print":
			material.shader = _shader("print")
			material.set_shader_parameter("atlas",_load(what.get("atlas","") if what.get("atlas","") else prints if prints else folder+"/prints.png"))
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

## A chest that rises under a blanket: cloth within reach of middle, both in the metres of
## the part, moves out by so much. Call it as often as it breathes.
func swell(node: Node3D, middle: Vector3, reach: float, by: float) -> void:
	for mesh: MeshInstance3D in _meshes(node):
		for i in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			if not material: continue
			material.set_shader_parameter("swell",Vector4(middle.x,middle.y,middle.z,reach))
			material.set_shader_parameter("swell_by",by)

func close() -> void:
	for name in SHEETS: RenderingServer.global_shader_parameter_set(name,null)
	materials.clear()
	_states.clear()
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
	var pose := _place.global_transform if _place.is_inside_tree() else _place.transform
	var at := pose.origin
	var turned := atan2(pose.basis.x.z*-1.,pose.basis.x.x)
	var lamps: Array = n.LAMPS
	var plan := [Vector4(at.x,at.y,at.z,turned),_v(n.LOW,lamps.size()/3),_v(n.SPAN,n.CELLS.x),n.FACES,n.FIELD,n.PICTURE,_v(n.EYE),_v(n.ROOM_LOW),_v(n.ROOM_HIGH),n.DUE,n.LEAN_X,n.LEAN_Y,n.LEAN_Z]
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
