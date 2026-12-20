extends RefCounted
## The visitor keeps the same chair pivot and silhouette while the wheels
## and old carpet contact stay fixed under the turning seat.

var cover := ShaderMaterial.new()
var guest: MeshInstance3D
var spindle: MeshInstance3D

func visitor(s,stem: Node3D,chair: Node3D) -> void:
	var base: Node3D = load("res://world/visitor.glb").instantiate()
	base.set_meta("movable",true)
	stem.add_child(base)
	cover.shader=load("res://world/visitor.gdshader")
	cover.set_shader_parameter("twill",load("res://world/finishes/twill.png"))
	cover.set_shader_parameter("scuffs",load("res://world/finishes/vinyl.png"))
	cover.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
	s._surface[s._mat.seat]=cover
	guest=base.get_node("Guest")
	spindle=base.get_node("Spindle")
	guest.material_override=cover
	spindle.material_override=cover
	guest.set_meta("movable",true)
	guest.reparent(chair,false)
	guest.position=Vector3.DOWN*.43
	for i in 5:
		var a := i*TAU/5.
		s._shade(stem,Vector3(sin(a)*.303,.0032,cos(a)*.303),Vector2(.135,.125))

var kitchen := ShaderMaterial.new()
var pot := ShaderMaterial.new()
var machine: MeshInstance3D
var glass: MeshInstance3D
var warm := true

func brewer(s,node: Node3D,counter: Node3D) -> void:
	var unit: Node3D=load("res://world/brewer.glb").instantiate()
	unit.set_meta("movable",true)
	node.add_child(unit)
	machine=unit.get_node("Coffee")
	glass=unit.get_node("Carafe")
	kitchen.shader=load("res://world/brewer.gdshader")
	kitchen.set_shader_parameter("patina",load("res://world/finishes/vinyl.png"))
	kitchen.set_shader_parameter("occlusion",load("res://world/finishes/contact_volume.png"))
	pot.shader=load("res://world/carafe.gdshader")
	pot.set_shader_parameter("scale_ink",load("res://world/finishes/cups.png"))
	s._surface[s._mat.bottle]=kitchen
	machine.material_override=kitchen
	glass.material_override=pot
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._shade(node,Vector3(0,-.001,0),Vector2(.576,.538))
	s._shade(node,Vector3(-.34,-.001,.196),Vector2(.142,.156))
	s._shade(node,Vector3(-.236,-.0009,.14),Vector2(.177,.176))
	s._card(node,Vector3(0,.392,.174),Vector2(.317,.085),"roast")
	s._b(node,Vector3(-.131,.39,.183),Vector3(.023,.029,.009),"amber")
	s._card(counter,Vector3(.218,.9186,.459),Vector2(.125,.121),"coffee_ring",15.).rotation.x=-PI*.5

func power(on: bool) -> void:
	if warm==on:
		return
	warm=on
	kitchen.set_shader_parameter("hot",on)
	pot.set_shader_parameter("hot",on)
