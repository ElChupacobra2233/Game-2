extends RefCounted
## The reserve cruiser stands in the lot where the flood found it, distinct from
## Vega's dispatched car. Somebody left her tail lamps on. The model and its
## sheets come out of tools/storm/car_sedan.py, which knows where she is parked.

const SURFACES := ["Body","Glass","Tail","Marker","Headlamp","Beacon"]
const PARK := Vector3(5.6,-.61,-31.)
const SCALE := Vector3.ONE
const YAW := -2.45
const STOP := Vector3(.820,.710,-2.528)
const SIDE := Vector3(.955,.652,2.25)
const SEAT := Vector3(0.,1.015,1.085)

var corner: ShaderMaterial

static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP,YAW).scaled(SCALE),PARK)

## The air glows in front of a lamp. A card at the lamp itself would be cut off
## where the corners of the car stand out before it.
static func _before(point: Vector3) -> Vector3:
	return point.move_toward(SEAT,.8)

## Sheets and rain for anything that drives.
static func coat(world, name_: String, sheet: Texture2D, relief: Texture2D) -> ShaderMaterial:
	var mat: ShaderMaterial = world._weather(name_,true)
	mat.set_shader_parameter("sheet",sheet)
	mat.set_shader_parameter("relief",relief)
	mat.set_shader_parameter("drops",preload("res://storm/car_rain.png"))
	return mat

func build(world) -> ShaderMaterial:
	var lamps: ShaderMaterial
	var body := preload("res://storm/sedan/sedan.glb").instantiate()
	body.name = "Reserve car"
	body.transform = frame()
	world._scenery.add_child(body)
	var trim: MeshInstance3D = body.get_node("CountySedan")
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.layers = 2
	var sheet := preload("res://storm/car_sheet.png")
	var relief := preload("res://storm/car_relief.png")
	var pane := -1
	for i in trim.mesh.get_surface_count():
		var surface := trim.mesh.surface_get_material(i).resource_name
		var finish := coat(world,"county",sheet,relief)
		finish.set_shader_parameter("part",SURFACES.find(surface))
		if surface=="Headlamp": lamps = finish
		elif surface=="Marker": corner = finish
		elif surface=="Glass": pane = i
		trim.set_surface_override_material(i,finish)
		world._coats.append(finish)
	# The flood shows her panes closed. Up here one looks through them.
	world._mirror(trim)
	var glass := coat(world,"windshield",sheet,relief)
	glass.set_shader_parameter("part",SURFACES.find("Glass"))
	glass.render_priority = -4
	trim.set_surface_override_material(pane,glass)
	for s: float in [-1.,1.]:
		var center: Vector3 = body.transform*(STOP*Vector3(s,1.,1.)-Vector3.BACK*.07)
		world._water.set_shader_parameter("stop_left" if s>0. else "stop_right",center)
		# The far lamp turns round the corner of the car. Its inner bulb is in sight.
		var shown := STOP*Vector3(s*(.93 if s>0. else .80),1.,1.)
		var halo: ShaderMaterial = world._glow(_before(body.transform*shown),Color("ff0a03"),1.62 if s>0. else 1.18)
		halo.set_shader_parameter("strength",.50 if s>0. else .40)
	var amber: ShaderMaterial = world._glow(_before(body.transform*SIDE),Color("ff4d09"),.64)
	amber.set_shader_parameter("strength",.42)
	return lamps
