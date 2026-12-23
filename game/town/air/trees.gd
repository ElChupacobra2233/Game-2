extends RefCounted
## Trees, ferns and grass a player can walk up to. tools/town/air/trees.py grows
## them. Those farther off stand on plates, open_air.gd plants both.

const FILE := "res://town/air/trees"
const KINDS := {"fir":["fir_old"],"sapling":["fir_young"],"alder":["alder_a","alder_b"],"fern":["fern_a","fern_b"],"grass":["grass_a","grass_b"]}
# Height, metres that the top gives in a squall, tint at 0 and at 1.
const LOOKS := {
	"fir_young":[3.3,.05,Color(.86,.86,.84),Color(1.10,1.04,.92)],
	"fir_middle":[9.5,.12,Color(.82,.94,.86),Color(1.12,1.12,.90)],
	"fir_old":[24.,.30,Color(.80,.90,.84),Color(1.08,1.06,.90)],
	"alder_a":[9.5,.16,Color(.52,.50,.46),Color(.92,.90,.84)],
	"alder_b":[7.,.14,Color(.52,.50,.46),Color(.92,.90,.84)],
	"fern_a":[.6,.03,Color(.72,.82,.70),Color(1.15,1.10,.90)],
	"fern_b":[.5,.03,Color(.85,.80,.72),Color(1.15,1.05,.90)],
	"grass_a":[.42,.05,Color(.55,.60,.52),Color(1.,.98,.84)],
	"grass_b":[.35,.05,Color(.58,.58,.54),Color(1.,.94,.82)],
	"mat":[1.,0.,Color(1.05,1.,.84),Color(1.9,1.75,1.4)],
	"leaves":[1.,0.,Color(.62,.60,.56),Color(1.1,1.,.88)],
	"stick":[1.,0.,Color(.55,.52,.46),Color(.95,.92,.86)],
	"sod":[1.,.004,Color(.75,.72,.66),Color(1.,.96,.86)],
}
# The plate that stands in for it from afar, and the size of that.
const FAR := {"fir_old":["fir_b",1.],"fir_middle":["fir_a",.42],"fir_young":["sapling_b",.8],"alder_a":["alder_b",.9],"alder_b":["alder_c",.8]}
static var _shapes := {}
static var _skins := {}

## Sheets and shapes go when the last place under the open sky has gone.
static func clear() -> void:
	_shapes.clear()
	_skins.clear()

static func shape(name: String) -> Mesh:
	if _shapes.is_empty():
		var all: Node = load(FILE+".glb").instantiate()
		for it: Node in all.find_children("*","MeshInstance3D",true,false): _shapes[str(it.name)] = it.mesh
		all.free()
	return _shapes[name]

static func _skin(air, name: String, open: float, many: bool, rim := true) -> ShaderMaterial:
	var key := "%s %.1f %s %s" % [name,open,many,rim]
	if not _skins.has(key):
		var look: Array = LOOKS[name]
		var values := {"sheet":FILE+"_sheet.png","form":FILE+"_form.png","tall":look[0],"give":look[1],"open":open,"many":many,
			"dark":Vector3(look[2].r,look[2].g,look[2].b),"pale":Vector3(look[3].r,look[3].g,look[3].b)}
		_skins[key] = air.finish("needles",values)
		if rim: _skins[key].next_pass = air.finish("needles_rim",values,-11)
	return _skins[key]

## One of them, by its own name or by its kind. Open is the share of the sky over it.
static func stand(air, parent: Node3D, kind: String, at: Vector3, turn: float, scale_ := 1., open := .7) -> MeshInstance3D:
	var name: String = kind
	if KINDS.has(kind): name = KINDS[kind][absi(int(at.x*7.+at.z*13.)) % KINDS[kind].size()]
	var it: MeshInstance3D = air._add(shape(name),name.to_pascal_case(),null,at,parent)
	# Wood has an edge of its own. Only sprays need the soft rim.
	for i in it.mesh.get_surface_count():
		it.set_surface_override_material(i,_skin(air,name,open,false,it.mesh.surface_get_material(i).resource_name=="spray"))
	it.basis = Basis(Vector3.UP,turn).scaled(Vector3.ONE*scale_)
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return it

## Many small ones in one draw. Each spot is a pose, sky the share of it over each.
static func scatter(air, parent: Node3D, name: String, spots: Array[Transform3D], sky: PackedFloat32Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = shape(name)
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i,spots[i])
		many.set_instance_custom_data(i,Color(1.,1.,1.,sky[i]))
	var it := MultiMeshInstance3D.new()
	it.multimesh = many
	it.name = name.to_pascal_case()
	it.material_override = _skin(air,name,1.,true)
	it.layers = air.LAYER
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(it,true)
	return it
