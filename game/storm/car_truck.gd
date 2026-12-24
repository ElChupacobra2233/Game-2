extends RefCounted
## The county's radio truck. She was parked too close to the windows to be
## fetched in time, and stands in front of them with the river to her hubs and
## every lamp dead. tools/storm/car_truck.py builds her for this very place.

const County := preload("res://storm/county.gd")
const PARK := Vector3(7.81,-.61,-5.92)
const YAW := -.973
## In the night that leaves the station she stands under the lamp of the west lot
## with her parking lights on, in sight of the south steps.
const LOT := Vector3(-10.6,-.61,6.6)
const LOT_YAW := .95
const PARTS := ["Enamel","Glass","Lens","Amber"]

func build(world) -> MeshInstance3D:
	var van := preload("res://storm/car_truck.glb").instantiate()
	van.name = "County radio service"
	van.transform = Transform3D(Basis(Vector3.UP,YAW),PARK)
	world._scenery.add_child(van)
	var truck: MeshInstance3D = van.get_node("RadioTruck")
	truck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	truck.layers = 2
	var sheet := preload("res://storm/car_truck_sheet.png")
	var relief := preload("res://storm/car_truck_relief.png")
	var pane := -1
	for i in truck.mesh.get_surface_count():
		var label := truck.mesh.surface_get_material(i).resource_name
		var finish := County.coat(world,"unit",sheet,relief)
		finish.set_shader_parameter("part",PARTS.find(label))
		if label=="Glass": pane = i
		truck.set_surface_override_material(i,finish)
		world._coats.append(finish)
	# Closed panes for the flood, open ones for whoever looks out.
	world._mirror(truck)
	var glass := County.coat(world,"windshield",sheet,relief)
	glass.render_priority = -4
	truck.set_surface_override_material(pane,glass)
	return truck
