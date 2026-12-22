extends SceneTree
## Export static obstructions for indirect contact and directional shadows.
## Animated contacts use small real-time decals.

class Structure extends "res://world/station.gd":
	var occupied: Array = []
	func _batch_static() -> void:
		_export(self,false)

	func _export(node: Node3D, annex: bool) -> void:
		for child in node.get_children():
			if child.has_meta("movable") or child.name=="TieLines":
				continue
			if child is MeshInstance3D:
				if child.mesh is QuadMesh:
					continue
				var bounds: AABB = child.global_transform * child.mesh.get_aabb()
				if bounds.size.length() < .07:
					continue
				if annex and (bounds.end.z<4.09 or bounds.end.x<1.05):
					continue
				occupied.append([bounds.position.x,bounds.position.y,bounds.position.z,bounds.end.x,bounds.end.y,bounds.end.z])
			elif child is Node3D:
				_export(child,annex)

	# A shell hung by the collar is almost flat at the shoulder. A solid
	# box here erases the spill between the coats and over the baseboard.
	# Group mesh samples by two-texel cells against the wall instead.
	func _drape_bake(key:String)->void:
		const TILE := 1./16.
		var samples:Dictionary={}
		var hanger:=find_child(key,true,false)
		assert(hanger!=null,"Missing coat in the vestibule")
		for part:MeshInstance3D in hanger.find_children("*","MeshInstance3D",true,false):
			var points:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for point in points:
				var p:Vector3=part.global_transform*point
				var index:=Vector2i(floori(p.y/TILE),floori(p.z/TILE))
				var extent:Vector2=samples.get(index,Vector2(p.x,p.x))
				samples[index]=Vector2(minf(p.x,extent.x),maxf(p.x,extent.y))
		for cell:Vector2i in samples:
			var depth:Vector2=samples[cell]
			occupied.append([depth.x-.008,cell.x*TILE,cell.y*TILE,depth.y+.008,(cell.x+1)*TILE,(cell.y+1)*TILE])

class LineRoom extends "res://world/line_room.gd":
	func _batch_static() -> void:
		pass

	# The shell is modelled in pieces as long as the room, and their boxes would
	# fill it up. Nothing in there reads this field any more.
	func _fixture(_parent: Node3D, _title: String) -> void:
		pass

func _initialize() -> void:
	call_deferred("_dump")

func _dump() -> void:
	var shell := Structure.new()
	var wing := LineRoom.new()
	root.add_child(shell)
	root.add_child(wing)
	shell._export(wing,true)
	# The runtime host owns the surveillance trolley. Only its fixed frame
	# enters the offline obstruction field for the rear corner.
	var cart:Node3D=preload("res://watch/watch.glb").instantiate()
	root.add_child(cart)
	cart.position=Vector3(-1.256,.0,2.716)
	cart.rotation.y=.68
	shell._export(cart,false)
	shell._drape_bake("RainShell")
	shell._drape_bake("SpareShell")
	# Match physically static neighbouring props without loading all of their
	# surfaces. No document, camera-only actor or phone is baked into the room.
	shell.occupied.append_array([
		[-1.325,.689,-.525,1.325,.76,.525],
		# Only the fixed column under the swivel and the brewer housing.
		# The upper chair turns and the carafe transmits light.
		[-2.107,.065,2.574,-2.003,.391,2.678],
		[-3.419,.92,3.547,-3.089,.981,3.876],
		[-3.412,.977,3.775,-3.104,1.358,3.857],
		[-3.417,1.246,3.53,-3.073,1.387,3.868],
		[-1.225,.095,-.433,1.225,.715,-.391],
		[-1.282,.012,-.456,-.69,.689,.436],
		[.69,.012,-.456,1.282,.689,.436],
		[1.47,0.,4.22,2.89,.771,4.82],
		[1.47,.768,4.22,2.89,1.14,4.743],
		[1.47,1.139,4.22,2.89,1.482,4.624],
		[4.179,.769,4.784,4.748,2.12,7.214],
		# Payroll case, timber backboard, foot, card rack and dial bezel.
		[.699,1.23,6.702,.841,1.689,7.058],
		[.837,1.181,6.667,.872,1.739,7.304],
		[.757,1.201,6.689,.842,1.234,7.068],
		[.79,1.282,7.086,.842,1.677,7.259],
		[.671,1.394,6.779,.701,1.595,6.976],
	])
	var path := ProjectSettings.globalize_path("res://../build/station")
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path+"/volumes.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(shell.occupied))
	print(shell.occupied.size()," volumes exported")
	quit()
