extends RefCounted
## Whoever stands in the flooded lot, seen by lightning for less than a second
## and held in sight during the last call. tools/storm/figures.py has cut the
## coat, sewn it and hung it on a body. The hood keeps the face.
##
## The origin lies halfway between the ankles, on the asphalt.
const MODEL := preload("res://storm/figure_watcher.glb")
const RELIEF := preload("res://storm/figure_watcher_relief.png")
const Rain := preload("res://storm/figure_rain.gd")
const Rainfall := preload("res://storm/rainfall.gd")
# One foot stands a little in front of the other.
const STANCE := .384

var figure: MeshInstance3D
var twin: MeshInstance3D
var mist: MeshInstance3D
var ring: MeshInstance3D
var _spray: Array[MeshInstance3D] = []

func build(world, place: Vector3) -> void:
	var stock := MODEL.instantiate()
	var mesh: Mesh = stock.get_child(0).mesh
	figure = world._add(mesh,"Spare coat",_coat(world,"oilskin"),place)
	figure.material_override.render_priority = -5
	figure.visible = false
	twin = world._mirror(figure)
	twin.material_override = _coat(world,"figure_twin")
	twin.visible = false
	stock.free()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(11.,4.2)
	mist = world._add(sheet,"Mist behind the caller",world._weather("backlight",true))
	mist.material_override.render_priority = -6
	mist.visible = false
	var pool := PlaneMesh.new()
	pool.size = Vector2(.76,.76)
	ring = world._add(pool,"Rings round the cord",world._weather("cord_ring"),place)
	ring.material_override.render_priority = -6
	ring.extra_cull_margin = .6
	ring.visible = false

## Rain bounces off the hood and the shoulders and runs from the hem.
func wet(world, drops: ShaderMaterial, places: Array) -> void:
	for spot: Array in places:
		var stood := Transform3D(Basis(Vector3.UP,spot[1]),spot[0])
		var fall := Rainfall.new()
		fall._rng.seed = 41
		for i in range(0,Rain.TOPS.size(),3):
			fall._quad(stood*Vector3(Rain.TOPS[i],Rain.TOPS[i+1],Rain.TOPS[i+2]),0.,Rainfall.BURST)
		for i in range(0,Rain.HEM.size(),3):
			fall._quad(stood*Vector3(Rain.HEM[i],Rain.HEM[i+1],Rain.HEM[i+2]),fall._rng.randf_range(3.4,5.2),Rainfall.DRIP)
		fall._place(world,"Rain on the coat",drops)
		var shown: MeshInstance3D = world._scenery.get_child(-1)
		shown.visible = false
		shown.set_meta("at",spot[0])
		_spray.append(shown)

func stand(place: Vector3, yaw: float) -> void:
	figure.position = place
	figure.rotation.y = yaw
	mist.position = place+Vector3(0.,2.05,-1.3)
	ring.position = figure.transform*Rain.CORD

## The flood and the rain keep to what the coat does.
func follow() -> void:
	var seen: float = figure.material_override.get_shader_parameter("presence")
	twin.visible = figure.visible and seen>.01
	ring.visible = twin.visible
	ring.material_override.set_shader_parameter("presence",seen)
	twin.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*figure.basis,Vector3(figure.position.x,twin.position.y,figure.position.z))
	twin.material_override.set_shader_parameter("presence",seen)
	twin.material_override.set_shader_parameter("held",figure.material_override.get_shader_parameter("held"))
	for shown in _spray: shown.visible = figure.visible and seen>.5 and figure.position.is_equal_approx(shown.get_meta("at"))

## Where the water parts, for storm/night_water.gdshader.
func contact() -> Vector4:
	return Vector4(figure.position.x,figure.position.z,figure.rotation.y-STANCE,figure.position.y)

func _coat(world, name_: String) -> ShaderMaterial:
	var mat: ShaderMaterial = world._weather(name_,true)
	mat.set_shader_parameter("relief",RELIEF)
	mat.set_shader_parameter("presence",1.)
	mat.set_shader_parameter("held",false)
	return mat
