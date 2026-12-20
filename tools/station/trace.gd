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

class LineRoom extends "res://world/line_room.gd":
	func _batch_static() -> void:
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
		[-.86,.859,6.204,-.75,1.77,6.564],
		[-.869,1.688,6.263,-.739,1.874,6.489],
		[-.856,.841,5.505,-.748,1.782,5.934],
		[-.856,1.031,5.428,-.739,1.678,5.997],
		[-.874,1.71,5.599,-.713,1.888,5.821],
		[.698,1.235,6.711,.862,1.685,7.052],
		[.837,1.181,6.667,.872,1.739,7.304],
		[.812,1.27,7.066,.862,1.655,7.277],
	])
	var path := ProjectSettings.globalize_path("res://../build/station")
	DirAccess.make_dir_recursive_absolute(path)
	var file := FileAccess.open(path+"/volumes.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(shell.occupied))
	print(shell.occupied.size()," volumes exported")
	quit()
