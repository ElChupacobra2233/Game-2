extends RefCounted
## The four things that she needs in the opening: the SPEAKER key, the night sheet, the
## flashlight in its clips and the radio in its charger. They stand here until the real
## station hub brings its own. Built by tools/town/first/build.py.
##
##	var it := First.thing("sheet")		its middle belongs where hub_plain.gd has the thing
##	First.dated(it,true)				today's date stands on the sheet
##	First.burn(it,.7)					the red lamp in the glass beside the SPEAKER key
##	First.taken(it,true)				flashlight or radio is gone, board and charger stay

const HOME := "res://town/first/"
const HALL := 64	# The layer that only the flashlight lights, see world/hall.gd.
## The key lies on the slope of the telephone, below the others: its place there, and the
## middle of its lamp as seen from it.
const SPOT := {"speaker":Transform3D(Basis(Vector3(.6592315,0.,-.75194),Vector3(.3071992,.9127394,.2693239),Vector3(.6863253,-.4085422,.6017066)),Vector3(-.64256,.81246,.0186))}
const LAMP := Vector3(.027,-.002,0.)
const PARTS := {"speaker":["key"],"sheet":["sheet_shade","sheet"],"flashlight":["board_shade","board","torch"],"handset":["charger_shade","charger","radio"]}

static func thing(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize()
	var lit: Array[ShaderMaterial] = []
	for part: String in PARTS[id]:
		var model: Node = load(HOME+part+".glb").instantiate()
		var piece := MeshInstance3D.new()
		piece.name = part
		piece.mesh = model.find_children("*","MeshInstance3D",true,false)[0].mesh
		model.free()
		root.add_child(piece)
		var stock := ShaderMaterial.new()
		piece.material_override = stock
		if part.ends_with("_shade"):
			stock.shader = load(HOME+"first_shade.gdshader")
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif part=="key":
			stock.shader = load(HOME+"first_key.gdshader")
			stock.set_shader_parameter("word",load(HOME+"key_word.png"))
			stock.set_shader_parameter("wear",load("res://desk/lacquer.png"))
			stock.set_shader_parameter("touch",load("res://desk/touch.png"))
		elif part=="sheet":
			stock.shader = load("res://desk/paper.gdshader")
			stock.set_shader_parameter("rag",load("res://art/rag.png"))
			stock.set_shader_parameter("crumple",load("res://desk/crumple.png"))
			stock.set_shader_parameter("touch",load("res://desk/touch.png"))
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			piece.layers = HALL
			lit.append(stock)
			if part=="torch":
				stock.shader = load(HOME+"first_torch.gdshader")
				for sheet in ["surface","relief","stuff"]: stock.set_shader_parameter(sheet,load(HOME+"torch_"+sheet+".png"))
			else:
				stock.shader = load(HOME+"first_wall.gdshader")
				stock.set_shader_parameter("prints",load(HOME+"wall.png"))
				stock.set_shader_parameter("grit",load("res://world/finishes/hall_paint_grit.png"))
	if id=="sheet": dated(root,false)
	if not lit.is_empty(): root.tree_entered.connect(_light.bind(root,lit),CONNECT_ONE_SHOT)
	return root

## The hall tells its materials how bright it is. Find it, wherever this hangs.
static func _light(root: Node3D, lit: Array[ShaderMaterial]) -> void:
	var look: Array[Node] = [root.get_tree().root]
	for depth in 6:
		var next: Array[Node] = []
		for node in look:
			var hall = node.get("_hall")
			if hall is Object and hall.has_method("adopt"):
				for stock in lit: hall.adopt(stock)
				return
			next.append_array(node.get_children())
		look = next
	push_warning("No hall lights the things on its wall")

static func dated(node: Node3D, on: bool) -> void:
	var page := "sheet_dated" if on else "sheet"
	if node.get_meta("page","")==page: return
	node.set_meta("page",page)
	node.get_node("sheet").material_override.set_shader_parameter("ink",load(HOME+page+".png"))

static func burn(node: Node3D, burns: float) -> void:
	node.get_node("key").material_override.set_shader_parameter("burns",burns)

static func taken(node: Node3D, gone: bool) -> void:
	for part in ["torch","radio"]:
		if node.has_node(part): node.get_node(part).visible = not gone
