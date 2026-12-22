extends Node3D
## Shared materials and environmental rig for distant analog camera locations.
## Measurements in metres, local +Z faces the camera. No physics or audio here.

const Batch = preload("res://storm/batch.gd")
const WEATHER := preload("res://storm/weather.png")
const SIGNS := preload("res://storm/relay/signs.png")
const INK := Color("161e21")
const RUBBER := Color("171a19")
const GLASS := Color("1b313a")
const METAL := Color("555e61")
const ZINC := Color("a5adab")
const WHITE := Color("dedcc8")
const ROAD := Color("e29e2d")
const SAND := Color("878777")
const PINE := Color("705239")
const RED := Color("963f2f")
const ORANGE := Color("ffba6a")
const CYAN := Color("90d8f4")
const STEADY := Color("97f3af")
const STOP := Color("ff4524")

var eye := Vector3(0.,5.,12.)
var aim := Vector3(0.,2.,-2.)
var fov := 49.
var site := Batch.new()
var signs := Batch.new()
var wet := ShaderMaterial.new()
var letters := StandardMaterial3D.new()
var flood: MeshInstance3D
var water: ShaderMaterial
var _rain := -1.
var _fir := ShaderMaterial.new()
var _spray := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = name.hash()
	wet.shader = preload("res://storm/relay/wet.gdshader")
	wet.set_shader_parameter("weather",WEATHER)
	letters.albedo_texture = SIGNS
	letters.cull_mode = BaseMaterial3D.CULL_DISABLED
	letters.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	letters.albedo_color = Color("d2d7d1")
	model()
	add(site.mesh(),"Buildings and works",wet)
	add(signs.mesh(),"Markers and gauges",letters)
	site = null
	signs = null
	_valley()
	_downpour()

func model() -> void:
	pass

func conditions(_state: Dictionary) -> void:
	pass

func pulse(_t: float, _reduced: bool) -> void:
	pass

func rand(low: float, high: float) -> float:
	return _rng.randf_range(low,high)

func add(shape: Mesh, label: String, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = shape
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position = at
	obj.layers = 2
	add_child(obj)
	return obj

func sign_id(batch: Batch, code: int, center: Vector3, size: Vector2,
		rot := Basis.IDENTITY) -> void:
	var x := rot.x*size.x*.5
	var y := rot.y*size.y*.5
	var u := (code/8)*.25
	var v := (code%8)*.125
	var h := 1. if code == 24 else .125
	batch.quad(center-x+y,center+x+y,center+x-y,center-x-y,Color.WHITE,
			u+.001,u+.249,v+.001,v+h-.001)

func area_light(at: Vector3, tint: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.light_cull_mask = 2
	light.layers |= 2
	light.omni_range = radius
	light.omni_attenuation = .76
	light.position = at
	add_child(light)
	return light

func lit(tint: Color, energy := 1.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission_energy_multiplier = energy
	mat.emission = tint
	return mat

func halo(at: Vector3, tint: Color, diameter: float) -> MeshInstance3D:
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE*diameter
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://storm/bloom.gdshader")
	mat.set_shader_parameter("tint",tint)
	var beam := add(plane,"Halation",mat,at)
	beam.extra_cull_margin = diameter
	return beam

func signal_lamp(at: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var light := SphereMesh.new()
	light.radial_segments = 12
	light.rings = 5
	light.height = 2.*radius
	light.radius = radius
	var body := add(light,"Signal",lit(color,1.6),at)
	var beam := halo(at+Vector3.BACK*radius,color,radius*14.)
	beam.reparent(body)
	return body

func channel_surface(lamp: Vector3, tint: Color, reservoir := false) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(93.,97.)
	water = ShaderMaterial.new()
	water.shader = preload("res://storm/relay/flood.gdshader")
	water.set_shader_parameter("weather",WEATHER)
	water.set_shader_parameter("lamp",lamp)
	water.set_shader_parameter("color",tint)
	water.set_shader_parameter("reservoir",reservoir)
	flood = add(plane,"Waterline",water)

func weather(state: Dictionary) -> void:
	var intensity := snappedf(clampf(float(state.get("rain",.67)),0.,1.),.01)
	if _rain != intensity:
		_rain = intensity
		_spray.set_shader_parameter("rain",intensity)
		_fir.set_shader_parameter("rain",intensity)
		if water:
			water.set_shader_parameter("rain",intensity)

func _valley() -> void:
	var sky := SphereMesh.new()
	sky.radius = 124.
	sky.height = 248.
	sky.radial_segments = 24
	sky.rings = 10
	var raincloud := ShaderMaterial.new()
	raincloud.shader = preload("res://storm/sky.gdshader")
	raincloud.set_shader_parameter("weather",WEATHER)
	add(sky,"Overcast",raincloud)
	var forest := Batch.new()
	var ridge := Batch.new()
	for row in range(5):
		var last := Vector3.ZERO
		for i in range(90):
			var x := -75.+i*1.7
			var gust := sin(x*.142+row*41.)*1.53
			var base := Vector3(x,-1.6+row*1.32+gust,-27.-row*9.)
			var root := base+Vector3(rand(-1.2,1.2),rand(-.67,.91),rand(-3.,2.))
			var height := rand(7.1,18.1)+row*1.63
			var side := Vector3.RIGHT*height*rand(.137,.212)
			var top := root + Vector3.UP*height
			var u := (i%4)*.25
			forest.quad(top-side,top+side,root+side,root-side,Color.WHITE,u,u+.25)
			# A lip of bracken sits in front of the lowest possible
			# roots, leaving no sky between a high camera and the stand.
			var edge := base+Vector3(.0,1.61+.172*sin(x*1.34),2.61)
			if i > 0:
				var down := Vector3.DOWN * 39.
				ridge.quad(last,edge,edge+down,last+down,Color.WHITE)
			last = edge
	_fir.shader = preload("res://storm/fir.gdshader")
	_fir.set_shader_parameter("tree",preload("res://storm/fir.png"))
	_fir.set_shader_parameter("valley",true)
	_fir.set_shader_parameter("relay",true)
	add(forest.mesh(),"Hillside",_fir)
	var valley := ShaderMaterial.new()
	valley.shader = preload("res://storm/timber.gdshader")
	valley.set_shader_parameter("weather",WEATHER)
	valley.set_shader_parameter("relay",true)
	add(ridge.mesh(),"Bank",valley)

func _downpour() -> void:
	var rain := Batch.new()
	for i in range(2530):
		var p := Vector3(rand(-17.,17.),0.,rand(-17.,eye.z-1.3))
		var side := Vector3.RIGHT*rand(.003,.011)
		var streak := Vector3(.174,-1.,.03)*rand(.08,.32)
		var data := Color(_rng.randf(),_rng.randf(),rand(.18,.74))
		rain.quad(p-side,p+side,p+side+streak,p-side+streak,data)
	_spray.shader = preload("res://storm/spray.gdshader")
	_spray.set_shader_parameter("electricity",.0)
	_spray.render_priority = -1
	var curtain := add(rain.mesh(),"Rain",_spray)
	curtain.scale.y = maxf(1.,maxf(aim.y+6.,eye.y+2.)/7.)
	curtain.extra_cull_margin = 25.

func contact(pose: Transform3D, extent: Vector2) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = extent
	var occlusion := ShaderMaterial.new()
	occlusion.shader = preload("res://storm/relay/contact.gdshader")
	occlusion.render_priority = -4
	var shadow := add(plane,"Contact shadow",occlusion)
	shadow.transform = pose
	return shadow
