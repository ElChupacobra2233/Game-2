extends RefCounted
## What tools/town/exchange/front_set.py made: the exchange as one sees it from the lot.
##
##	var front := Front.build(air)		# air is the OpenAir of the place
##	add_child(front)
##	front.get_node("leaf_front").rotation.y = leaf.rotation.y	# with every swing of the door

const HERE := "res://town/exchange/"
## Rough, metal, grain. The colours are in the model.
const FINISH := {
	"cement":[.92,0.,0.],"door_wood":[.62,0.,.55],"timber":[.85,0.,1.],"sash_paint":[.6,.1,0.],"zinc":[.55,.8,0.],"iron":[.7,.5,0.],"brass":[.4,.9,0.],
	"enamel":[.3,0.,0.],"enamel_in":[.35,0.,0.],"felt":[.95,0.,0.],"porcelain":[.25,0.,0.],"bark":[.95,0.,.8],"leaf":[.8,0.,0.],"apple":[.55,0.,0.],"bulb":[.3,0.,0.],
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
		"block": return air.solid(HERE+"front",true,{"metres":1.219})
		"pane": return air.finish("glass",{"runs":air.STORM+"pane_runs.png","rain":.3,"dirt":.3})
		"sign":
			var paint := StandardMaterial3D.new()
			paint.albedo_texture = load(HERE+"papers/sign.png")
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.roughness = .8
			return paint
	var f: Array = FINISH[stock]
	return air.plain(Color.WHITE,{"rough":f[0],"metal":f[1],"grain":f[2],"baked":true})
