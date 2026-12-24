extends Node3D
## The river at the foot of Kit's lane, and the county car that stands in it.
## place.gd tells it how high the water is and whether the battery still holds.

const HERE := "res://town/kit/"
const GLASS := Vector3(0.,1.143,.622)		# Middle of the windshield, in the car.
const WINDOW := Vector3(.745,1.178,.16)		# Where the cord comes over the glass.
const YAW := -1.12
const NOSE := .20

var car := Transform3D.IDENTITY
var _sedan: Node3D
## Its model is not drawn while nobody can see down to the water.
var near := true:
	set(value):
		near = value
		if _sedan: _sedan.visible = value
var _stuffs: Array[ShaderMaterial] = []
var _panes: ShaderMaterial
var _phone: ShaderMaterial
var _water: MeshInstance3D
var _time := 0.
var _glow: OmniLight3D

## At is the middle of the windshield, in metres of the place.
func build(at: Vector3, level: float) -> void:
	var turn := Basis(Vector3.UP,YAW)*Basis(Vector3.RIGHT,NOSE)
	car = Transform3D(turn,at-turn*GLASS)
	var sedan: Node3D = load(HERE+"sedan.glb").instantiate()
	add_child(sedan)
	_sedan = sedan
	sedan.transform = car
	var parts := {"Body":0,"Glass":1,"Tail":2,"Marker":3,"Headlamp":4,"Beacon":5}
	for mesh: MeshInstance3D in sedan.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var m := _stuff("drowned")
			m.set_shader_parameter("part",parts.get(mesh.mesh.surface_get_material(i).resource_name,0))
			m.set_shader_parameter("sheet",load("res://storm/car_sheet.png"))
			m.set_shader_parameter("relief",load("res://storm/car_relief.png"))
			if m.get_shader_parameter("part")==1: _panes = m
			mesh.set_surface_override_material(i,m)
	var handset: Node3D = load(HERE+"phone.glb").instantiate()
	add_child(handset)
	handset.position = car*WINDOW
	handset.rotation.y = YAW
	_phone = _stuff("phone")
	for mesh: MeshInstance3D in handset.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = _phone
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bed(at)
	_water = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(130.,52.)
	_water.mesh = sheet
	_water.material_override = _stuff("river")
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.position = Vector3(0.,level,-29.6)
	add_child(_water)
	_water.material_override.set_shader_parameter("bank",to_global(Vector3(0.,0.,-46.)).z)
	# What comes up through the water on to the posts and the boards.
	_glow = OmniLight3D.new()
	_glow.light_color = Color("d8e0a0")
	_glow.omni_range = 6.
	_glow.light_specular = .1
	_glow.position = car*Vector3(0.,1.1,3.3)
	add_child(_glow)
	tell(level,1.)

func _stuff(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE+name_+".gdshader")
	_stuffs.append(m)
	return m

## The bank under water: steep from the lane, a hollow where the nose stands and
## a hump of silt under the tail.
func _bed(at: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := 28
	var long := 24
	var nose := car*Vector3(0.,.0,2.2)
	var tail := car*Vector3(0.,.0,-1.4)
	for j in long+1:
		for i in wide+1:
			var p := Vector3(lerpf(-13.,13.,i/float(wide)),0.,lerpf(-3.3,-24.,j/float(long)))
			p.y = lerpf(-.35,-2.95,smoothstep(-3.4,-7.6,p.z))
			var to := Vector2(p.x-tail.x,p.z-tail.z)
			p.y = maxf(p.y,lerpf(p.y,tail.y+.12,exp(-to.length_squared()/3.2)))
			to = Vector2(p.x-nose.x,p.z-nose.z)
			p.y = lerpf(p.y,minf(p.y,nose.y+.10),exp(-to.length_squared()/2.))
			tool.add_vertex(p)
	for j in long:
		for i in wide:
			var a := j*(wide+1)+i
			for k: int in [a,a+1,a+wide+1,a+1,a+wide+2,a+wide+1]: tool.add_index(k)
	var bed := MeshInstance3D.new()
	bed.mesh = tool.commit()
	bed.material_override = _stuff("bed")
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)

## How high the river stands, and what is left in the battery.
func tell(level: float, power: float) -> void:
	_water.position.y = level
	for m in _stuffs:
		m.set_shader_parameter("car",global_transform*car)
		m.set_shader_parameter("level",to_global(Vector3(0.,level,0.)).y)
		m.set_shader_parameter("power",power)
		m.set_shader_parameter("pilot",to_global(handset()))
	_glow.light_energy = .30*power

func run(dt: float) -> void:
	_time += dt
	_panes.set_shader_parameter("wipe",_time)
	_phone.set_shader_parameter("flow_time",_time)

func handset() -> Vector3: return car*WINDOW+Basis(Vector3.UP,YAW)*Vector3(.15,-.44,.02)
