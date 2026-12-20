extends RefCounted
## Flooded reserve cruiser on the low apron, distinct from Vega's dispatched car.
## Depth and scale are staged for the county road beyond the lot.

const Batch = preload("res://storm/batch.gd")
const SURFACES := ["Paint","Glass","Chrome","Rubber","Metal","Livery","Plate","Tail","Marker","Headlamp","Beacon"]
const PARK := Vector3(10.97,-1.001,-61.893)
const SCALE := Vector3(2.793,2.917,2.793)
const YAW := -2.45
const STOP := Vector3(.820,.710,-2.528)

var corner: ShaderMaterial

static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP,YAW).scaled(SCALE),PARK)

func build(world) -> ShaderMaterial:
	var lamps: ShaderMaterial
	var body := preload("res://storm/sedan/sedan.glb").instantiate()
	body.name = "Reserve car"
	body.transform = frame()
	world._scenery.add_child(body)
	var trim: MeshInstance3D = body.get_node("CountySedan")
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.layers = 2
	for i in trim.mesh.get_surface_count():
		var finish: ShaderMaterial = world._weather("county",true)
		var surface := trim.mesh.surface_get_material(i).resource_name
		finish.set_shader_parameter("part",SURFACES.find(surface))
		if surface=="Headlamp":
			lamps = finish
		elif surface=="Marker":
			corner = finish
		finish.set_shader_parameter("lamp",world.LAMP)
		trim.set_surface_override_material(i,finish)
		world._coats.append(finish)
	for s: float in [-1.,1.]:
		var center: Vector3 = body.transform*(STOP*Vector3(s,1.,1.)-Vector3.BACK*.07)
		world._water.set_shader_parameter("stop_left" if s>0. else "stop_right",center)
		var halo: ShaderMaterial = world._glow(
			center + Vector3.BACK*.14,Color("ff0201"),2.91 if s>0. else 2.18)
		halo.set_shader_parameter("lens_type",1)
		halo.set_shader_parameter("strength",1. if s>0. else .93)
	var marker: Vector3 = body.transform*Vector3(1.016,.650,2.250)
	var amber: ShaderMaterial = world._glow(marker,Color("ff4d09"),1.23)
	amber.set_shader_parameter("strength",.883)
	# The shadow and lower silhouette wrap across the flooded median.
	var shell := Batch.new()
	shell.local = body.transform
	shell.box(Vector3(.0,.61,.0),Vector3(1.88,.62,5.14),Color("243749"))
	shell.box(Vector3(.0,1.06,-.28),Vector3(1.71,.62,2.74),Color("0e1c2c"))
	for z in [-1.474,1.448]:
		shell.rod(Vector3(-.98,.343,z),Vector3(.98,.343,z),.343,Color("101316"),12)
	world._mirror(shell.mesh())
	return lamps
