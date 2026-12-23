extends SceneTree
## Calls everything in people.gd once and says what is wrong with it.
##	godot --headless --path game -s ../tools/town/people/check.gd
func _init() -> void: run.call_deferred()
func run() -> void:
	var P = load("res://town/people/people.gd")
	var home := Node3D.new()
	root.add_child(home)
	var all := []
	for who in ["amos","owen","sol","ora"]: all.append(P.lying(home,who,Vector3.ZERO,PI))
	for who in ["owen","alice","ora","sol","dell","lyle"]:
		for on in ["bench","wall"]: all.append(P.seated(home,who,Vector3.ZERO,0.,{"on":on}))
		all.append(P.seated(home,who,Vector3.ZERO,0.,{"hood":true}))
		all.append(P.seated(home,who,Vector3.ZERO,0.,{"light":"line"}))
	all.append(P.crouched(home,"owen",Vector3.ZERO))
	for who in ["sol","lyle"]: all.append(P.standing(home,who,Vector3.ZERO))
	for on in ["bed","desk"]: all.append(P.cardigan(home,Vector3.ZERO,0.,{"on":on}))
	all.append_array([P.gap(home,Vector3.ZERO),P.hem(home,Vector3.ZERO),P.outline(home,Vector3.ZERO),P.bars(home,Vector3.ZERO),P.truck(home,Vector3.ZERO),P.wall_phone(home,Vector3.ZERO)])
	all[-1].hang(false); all[-1].put("taken")
	await process_frame
	for it: Node3D in all:
		var box := AABB()
		var count := 0
		for node: MeshInstance3D in it.find_children("*","MeshInstance3D",true,false):
			var b: AABB = node.transform*node.get_aabb()
			box = b if count==0 else box.merge(b)
			for i in node.mesh.get_surface_count(): count += node.mesh.surface_get_array_index_len(i)/3
			if node.layers!=1024 or not node.get_surface_override_material(0): print("WRONG  ",it.name," ",node.name)
		print("%-24s %6d triangles  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % [it.name,count,box.position.x,box.end.x,box.position.y,box.end.y,box.position.z,box.end.z])
	quit()
