extends RefCounted
## What tools/town/exchange/front_set.py made: the exchange as one sees it from the lot.
##
##	var front := Front.build(air)		# air is the OpenAir of the place
##	add_child(front)
##	front.get_node("leaf_front").rotation.y = leaf.rotation.y	# with every swing of the door

const HERE := "res://town/exchange/"
## Rough, metal, grain. The colours are in the model.
## front_sheets.py and tools/kit made the sheets of the other four.
const FINISH := {
	"timber":[.85,0.,1.],"sash_paint":[.6,.1,0.],"zinc":[.55,.8,0.],"iron":[.7,.5,0.],"brass":[.4,.9,0.],
	"enamel":[.3,0.,0.],"enamel_in":[.35,0.,0.],"felt":[.95,0.,0.],"porcelain":[.25,0.,0.],"leaf":[.8,0.,0.],"apple":[.55,0.,0.],"bulb":[.3,0.,0.],
}

static func build(air) -> Node3D:
	var root: Node3D = (load(HERE+"front.glb") as PackedScene).instantiate()
	root.name = "Front"
	for node: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i,_finish(air,node.mesh.surface_get_material(i).resource_name))
	return root

static func _finish(air, stock: String) -> Material:
	match stock:
		"block": return _laid(air,"res://town/finishes/block",{"metres":1.219,"tide":-.06})
		"cement": return _laid(air,"res://town/finishes/concrete",{"metres":2.4,"tide":-.30})
		"door_wood": return _laid(air,HERE+"front_wood",{"rain":.6})
		"bark": return _laid(air,HERE+"front_bark",{})
		"pane": return air.finish("glass",{"runs":air.STORM+"pane_runs.png","rain":.3,"dirt":.3})
		"sign":
			var paint := StandardMaterial3D.new()
			paint.albedo_texture = load(HERE+"papers/sign.png")
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.roughness = .8
			return paint
	var f: Array = FINISH[stock]
	return air.plain(Color.WHITE,{"rough":f[0],"metal":f[1],"grain":f[2],"baked":true})

## tide is how high the river has soaked it, in metres of the place.
static func _laid(air, path: String, values: Dictionary) -> Material:
	return air.finish(HERE+"front.gdshader",{"sheet":path+".webp","relief":path+"_relief.webp","weather":air.AIR+"noise.png"}.merged(values))
