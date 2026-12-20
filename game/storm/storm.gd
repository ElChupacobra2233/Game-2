extends Node3D
## Exterior seen from Bellwether's north and west windows.
## The skyline, reflected lamp positions and parking lot share one coordinate system.

signal thunder
signal witnessed

const Batch = preload("res://storm/batch.gd")
const WEATHER := preload("res://storm/weather.png")
const GLASS := preload("res://storm/glass.png")
const FIR := preload("res://storm/fir.png")
const WOOD := Color("#46382b")
const TAR := Color("#161d22")
const IRON := Color("#383e3e")
const ZINC := Color("#95a3a4")
const OCHRE := Color("#d79331")
const PAINT := Color("#c6c7b8")
const SODIUM := Color("#ffad61")
const MERCURY := Color("#8ed8ea")
const ASPHALT := -.61
const WATCHER := Vector3(-3.46, ASPHALT, -9.89)

var _rng := RandomNumberGenerator.new()
var _weather_materials: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _bulbs: Array[MeshInstance3D] = []
var _shimmer: Array[ShaderMaterial] = []
var _mirrors: Array[MeshInstance3D] = []
var _reflection := ShaderMaterial.new()
var _flood: MeshInstance3D
var _figure: MeshInstance3D
var _lightning: OmniLight3D
var _beacon: ShaderMaterial
var _glass: ShaderMaterial
var _spray: ShaderMaterial
var _water: ShaderMaterial
var _fir: ShaderMaterial
var _static_mat := StandardMaterial3D.new()
var _electricity := -1.
var _reflected_lights := -1.
var _storm := -1.
var _water_level := -1.
var _dread := 0
var _mission_time := 0.
var _age := 0.
var _next := 17.5
var _strike := -1.
var _thunder_delay := -1.
var _quiet := false
var _reduced_flash := false
var _witnessed := false
var _reveal_armed := false
var _watched := 0.
var _watching := true

func _ready() -> void:
	_rng.seed = 199711
	_static_mat.vertex_color_use_as_albedo = true
	_static_mat.vertex_color_is_srgb = true
	_static_mat.roughness = .59
	_static_mat.metallic = .14
	_static_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reflection.shader = preload("res://storm/reflection.gdshader")
	_skyline()
	_forest()
	_tower()
	_parking_lot()
	_vehicle()
	_watcher()
	_rain()
	_windows()
	_lightning = _light("Lightning", Vector3(-1.4,2.38,-2.13), Color("#c7eaff"), 0., 12.)
	_lightning.light_negative = false
	_lightning.omni_attenuation = .82
	sync({})

func _rand(low: float, high: float) -> float:
	return _rng.randf_range(low, high)

func _weather(name_: String, cloud_map := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://storm/" + name_ + ".gdshader")
	if cloud_map:
		mat.set_shader_parameter("weather", WEATHER)
	_weather_materials.append(mat)
	return mat

func _add(mesh: Mesh, label: String, material: Material=null,
		pos := Vector3.ZERO) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.material_override = material if material else _static_mat
	obj.position = pos
	obj.layers = 2
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return obj

func _mirror(mesh: Mesh) -> void:
	var mirror := _add(mesh,"Broken reflection",_reflection)
	mirror.scale = Vector3(1.,-1.,1.)
	_mirrors.append(mirror)

func _light(label: String, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.light_color = color
	light.light_energy = energy
	light.position = pos
	light.omni_range = reach
	light.shadow_enabled = false
	add_child(light)
	return light

func _skyline() -> void:
	var sky := SphereMesh.new()
	sky.radius = 147.
	sky.height = 294.
	sky.radial_segments = 32
	sky.rings = 12
	_add(sky, "November", _weather("sky", true))
	var mountains := Batch.new()
	var noise := FastNoiseLite.new()
	noise.seed = 1952
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 6
	noise.fractal_gain = .54
	noise.frequency = .026
	for radius in [122., 84., 54.]:
		var previous := Vector3.ZERO
		for i in range(641):
			var a := -PI*.96 + 1.64*PI*i/640.
			var p := Vector3(sin(a)*radius,0.,-cos(a)*radius)
			var h := noise.get_noise_2d(p.x,p.z)
			p.y = radius * (.16 + .17*h + .062 * cos(a * 5. + radius * .07)) + .10*radius - 4.
			if i > 0:
				var down := Vector3.DOWN * 57.
				mountains.quad(previous, p, p+down, previous+down, Color.WHITE)
			previous = p
	_add(mountains.mesh(), "Cascade foothills", _weather("valley",true))

func _forest() -> void:
	var trees := Batch.new()
	var grove := Batch.new()
	var index := 0
	for row in range(5):
		var r := 23. + row * 8.7
		var count := 37 + row * 24
		for i in range(count):
			var a := lerpf(-2.55, 1.49, (i + _rand(-.65,.65))/count)
			var origin := Vector3(sin(a), 0., -cos(a)) * (r + _rand(-2.,2.))
			var tall := _rand(6., 16.) + row * 2.
			if a > -.46 and a < .33:
				tall *= _rand(.51,.88)
				origin *= 1.43
			if a > -1.42 and a < -.98 and row == 0:
				tall *= 1.53
			origin.y = _rand(-1.25, 1.17)
			var side := Vector3(cos(a), 0., sin(a)) * tall * _rand(.125,.22)
			var tip := origin + Vector3(_rand(-.44,.40), tall, .0)
			var u := (index % 4) * .25
			trees.quad(tip-side, tip+side, origin+side, origin-side, Color.WHITE,u,u+.25)
			if row == 0 and tall > 8.:
				grove.rod(origin, tip.lerp(origin,.49), .157, WOOD, 5, .042)
			index += 1
	# Set the treeline on an uneven alluvial bank with brush at its foot.
	var bank := Batch.new()
	var previous: Array[Vector3] = []
	for i in range(226):
		var a := -2.65 + 4.3 * i / 225.
		var facing := Vector3(sin(a),0.,-cos(a))
		var r := 19.72 + .47*sin(a*4.) + .21*cos(a*11.)
		var top := _rand(.32,.88) + .28 * sin(a*9.)
		var current: Array[Vector3] = [
			facing * (r-.83) + Vector3.DOWN*.67,
			facing * (r+.55) + Vector3.UP * top,
			facing * (r+3.2) + Vector3.UP * (top+_rand(-.24,.34)),
			facing * (r+15.) + Vector3.UP * (top+.58)]
		if i > 0:
			for j in range(3):
				bank.quad(previous[j],current[j],current[j+1],previous[j+1], Color.WHITE)
		previous = current
		var shrub := facing * (r+_rand(.21,3.51)) + Vector3.UP*(top-.47)
		var width := Vector3(cos(a),0.,sin(a))*_rand(.39,1.02)
		var tip := shrub + Vector3.UP * _rand(.84,2.24)
		var u := (i%4)*.25
		trees.quad(tip-width,tip+width,shrub+width,shrub-width,Color.WHITE,u,u+.25)
	_add(bank.mesh(),"Drainage channel",_weather("bank",true))
	_fir = _weather("fir")
	_fir.set_shader_parameter("tree", FIR)
	_add(trees.mesh(), "Second growth", _fir)
	_add(grove.mesh(), "Wet bark")

func _tower() -> void:
	var tower := Batch.new()
	var center := Vector3(5.7,-.72,-63.)
	var base_width := 1.18
	var prev: Array[Vector3] = []
	for i in range(19):
		var ring: Array[Vector3] = []
		for j in range(3):
			var a := (j+.21)*TAU/3.
			var p := center + Vector3.UP*i*1.12 + Vector3(cos(a),0.,sin(a))*(base_width-i*.044)
			ring.append(p)
		var coat := Color("#96493a") if (i/3)%2 == 0 else ZINC
		for j in range(3):
			var n := (j+1)%3
			tower.bar(ring[j],ring[n],.047,coat)
			if i > 0:
				tower.bar(prev[j],ring[j],.088,coat)
				tower.bar(prev[j],ring[n],.058,coat)
				if i == 12:
					var anchor := center + (ring[j]-center) * 19.
					anchor.y = -.48
					tower.bar(ring[j],anchor,.039,IRON)
		prev = ring
	var top := center + Vector3.UP*20.16
	tower.rod(top,top+Vector3.UP*2.,.079,ZINC)
	for i in [-1.,1.]:
		tower.bar(top+Vector3.DOWN*1.4, top+Vector3(i*1.2,-1.4,0.),.08,ZINC)
		tower.box(top+Vector3(i*1.31,-1.34,0.), Vector3(.32,1.72,.22), PAINT)
	tower.rod(top+Vector3(0,-4.,0.),top+Vector3(-1.5,-4.,.56),.77,PAINT,16,.98)
	_add(tower.mesh(), "County relay 4")
	_beacon = _glow(top+Vector3.UP*2.15,Color("#ff2819"),3.8)
	_poles()

func _poles() -> void:
	var lines := Batch.new()
	var run := [Vector3(-36.,-.65,4.),Vector3(-17.,-.65,-10.7),
		Vector3(-7.8,-.65,-13.8),Vector3(9.12,-.65,-16.5),Vector3(29.,-.65,-17.1)]
	var prev := Vector3.ZERO
	for point: Vector3 in run:
		var top := point + Vector3.UP*6.38
		lines.rod(point,top,.168,WOOD,10,.106)
		lines.box(top-Vector3.UP*.33,Vector3(.15,.15,1.82),WOOD)
		for d in [-.76,0.,.76]:
			var p := top + Vector3(0.,-.13,d)
			lines.rod(p-Vector3.UP*.15,p,.075,TAR)
			lines.rod(p-Vector3.UP*.085,p-Vector3.UP*.024,.108,IRON)
			if prev != Vector3.ZERO:
				lines.cable(prev+Vector3(0.,-.13,d),p,.57,.023,TAR,16)
		if prev != Vector3.ZERO:
			lines.cable(prev-Vector3.UP*1.3,top-Vector3.UP*1.3,.83,.046,TAR,16)
			lines.cable(prev-Vector3.UP*1.44,top-Vector3.UP*1.55,1.12,.028,TAR,16)
		if top.x > -10.:
			var p := top + Vector3(.0,-1.03,.42)
			lines.rod(p-Vector3.UP*.5,p+Vector3.UP*.4,.27,ZINC,12)
			lines.rod(p+Vector3.UP*.32,p+Vector3.UP*.42,.29,IRON,12)
			lines.cable(p+Vector3.UP*.39,top,.22,.026,TAR)
		prev = top
	_mirror(_add(lines.mesh(), "Cedar poles").mesh)

func _glow(pos: Vector3, color: Color, size: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://storm/bloom.gdshader")
	mat.set_shader_parameter("tint",color)
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * size
	var halo := _add(plane, "Mist", mat, pos)
	halo.extra_cull_margin = size
	return mat

func _lamp(batch: Batch, pos: Vector3, tint: Color, angle: float) -> void:
	var direction := Vector3(sin(angle), 0., cos(angle))
	var bend := pos - direction*1.25 + Vector3.UP*.16
	var bottom := Vector3(bend.x,ASPHALT,bend.z)
	batch.rod(bottom,bottom+Vector3.UP*.84,.245, Color("#777563"), 10,.205)
	batch.rod(bottom,bend,.12,IRON,10,.057)
	batch.rod(bend-Vector3.UP*.5,bend+direction*.72,.042,IRON)
	batch.rod(bend,bend+direction*1.36,.059,IRON)
	batch.box(pos+Vector3.UP*.128,Vector3(.41,.18,.61),IRON,Basis(Vector3.UP,angle))
	batch.box(pos+Vector3.UP*.23,Vector3(.29,.061,.48),TAR,Basis(Vector3.UP,angle))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.55
	var cover := BoxMesh.new()
	cover.size = Vector3(.36,.098,.55)
	var bulb := _add(cover, "Refractor", mat, pos)
	bulb.rotation.y = angle
	_bulbs.append(bulb)
	_shimmer.append(_glow(pos-Vector3.UP*.041,tint, 4.6))
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://storm/mist.gdshader")
	mist.set_shader_parameter("tint",tint)
	mist.set_shader_parameter("weather",WEATHER)
	mist.render_priority = -2
	var veil := QuadMesh.new()
	veil.size = Vector2(6.5, 4.4)
	_add(veil,"Light shaft", mist, pos - Vector3.UP*2.2)
	_shimmer.append(mist)
	var lamp := _light("Yard light",pos-Vector3.UP*.21,tint,2.77,9.7)
	lamp.light_cull_mask = 2
	lamp.omni_attenuation = .78
	_lamps.append(lamp)

func _parking_lot() -> void:
	var park := Batch.new()
	_lamp(park, Vector3(-4.2,3.75,-10.), SODIUM, .73)
	_lamp(park, Vector3(-13.,3.8,3.65), SODIUM, 2.42)
	_lamp(park, Vector3(10.6,4.2,-18.), MERCURY, -1.27)
	# Crash barrier at the edge of the drainage channel.
	for i in range(16):
		var a := Vector3(-17.+2.21*i,ASPHALT,-18.6)
		park.bar(a,a+Vector3.UP*.96,.125,IRON)
		park.box(a+Vector3(1.09,.74,0),Vector3(2.27,.23,.046), ZINC)
		park.box(a+Vector3(1.09,.82,.02),Vector3(2.27,.045,.054), PAINT)
		if i%2 == 1:
			park.box(a+Vector3(0,.85,.067),Vector3(.17,.105,.042), OCHRE)
	# Sand barrels and a half submerged traffic barricade.
	for i in range(3):
		var base := Vector3(-7.63+i*1.1, ASPHALT, -7.72-i*.73)
		park.rod(base,base+Vector3.UP*.93,.35,Color("#ac4a19"),12,.29)
		for y in [.42,.68]:
			park.rod(base+Vector3.UP*y,base+Vector3.UP*(y+.143),.352-y*.064,PAINT,12,.345-y*.064)
		park.rod(base+Vector3.UP*.92,base+Vector3.UP*.956,.297,TAR,12)
	for side in [-1.,1.]:
		var top := Vector3(-11.+side*.88,.57,-.97)
		for s in [-1.,1.]:
			park.bar(top,top+Vector3(s*.47,-1.2,0.),.08,IRON)
	park.box(Vector3(-11.0,.4,-.97),Vector3(2.53,.28,.11),PAINT)
	for i in range(8):
		park.box(Vector3(-12.04+i*.3,.4,-.90),Vector3(.163,.29,.05),OCHRE,Basis(Vector3.BACK,.42))
	_mirror(_add(park.mesh(), "County works").mesh)
	var apron := PlaneMesh.new()
	apron.size = Vector2(178.,148.)
	_water = _weather("water",true)
	_water.render_priority = -9
	_flood = _add(apron, "High water", _water, Vector3(.0,-.42,-14.))

func _vehicle() -> void:
	var van := Batch.new()
	van.local = Transform3D(Basis(Vector3.UP,-.56),Vector3(3.9, ASPHALT, -7.6))
	var blue := Color("#1a4b65")
	var rubber := Color("#0f1214")
	var windshield := Color("#1b343e")
	van.box(Vector3(0.,.765,-.01),Vector3(1.95,.73,4.68),PAINT)
	van.box(Vector3(0.,1.067,-.07),Vector3(1.97,.17,4.45),blue)
	van.box(Vector3(0.,1.15,1.42),Vector3(1.88,.14,1.68),PAINT)
	van.box(Vector3(0.,1.425,-.63),Vector3(1.81,.61,2.99),windshield)
	van.box(Vector3(0.,1.748,-.61),Vector3(1.89,.10,3.15),PAINT)
	van.box(Vector3(0.,1.808,-.61),Vector3(1.70,.052,2.99),PAINT)
	var tilt := Basis(Vector3.RIGHT,.54)
	van.box(Vector3(0.,1.43,1.004),Vector3(1.83,.715,.052),windshield,tilt)
	for side in [-1.,1.]:
		for z in [-2.11,-1.21,-.37]:
			van.box(Vector3(side*.91,1.43,z),Vector3(.095,.59,.104),PAINT)
		van.box(Vector3(side*.916,1.43,1.012),Vector3(.082,.738,.082),PAINT,tilt)
		van.bar(Vector3(side*.152,1.21,1.21),Vector3(side*.68,1.29,1.157),.018,rubber)
		van.box(Vector3(side*.989,.61,-.02),Vector3(.045,.059,4.48),rubber)
		for z in [-1.42,1.42]:
			var p := Vector3(side*.92,.391,z)
			van.rod(p-Vector3.RIGHT*.137,p+Vector3.RIGHT*.137,.412,rubber,20)
			van.rod(p+Vector3.RIGHT*side*.132,p+Vector3.RIGHT*side*.159,.235,ZINC,16)
			van.rod(p+Vector3.RIGHT*side*.149,p+Vector3.RIGHT*side*.188,.125,IRON,10)
		for z in [-1.12,-.237]:
			van.box(Vector3(side*.995,1.009,z),Vector3(.045,.049,.24),ZINC)
		van.box(Vector3(side*1.01,1.28,.85),Vector3(.22,.052,.085),rubber)
		van.box(Vector3(side*1.119,1.33,.81),Vector3(.169,.15,.118),rubber)
		van.box(Vector3(side*.742,.943,2.344),Vector3(.38,.247,.085),ZINC)
		van.box(Vector3(side*.742,.935,2.387),Vector3(.322,.18,.035), Color("#e1dfcb"))
		van.box(Vector3(side*.742,.756,2.361),Vector3(.334,.073,.04), OCHRE)
		van.box(Vector3(side*.54,1.912,-.18),Vector3(.32,.136,.264),
				Color("#9b231e") if side > 0. else blue)
	van.box(Vector3(0.,1.844,-.18),Vector3(1.49,.081,.3),rubber)
	van.box(Vector3(0.,.916,2.34),Vector3(1.09,.32,.042),rubber)
	for j in range(6):
		van.box(Vector3(0.,.772+j*.054,2.364),Vector3(1.10,.018,.04),ZINC)
	van.box(Vector3(0.,.54,2.357),Vector3(2.01,.162,.16),ZINC)
	van.box(Vector3(0.,.555,2.446),Vector3(.328,.16,.018),PAINT)
	van.bar(Vector3(-.76,1.20,1.46),Vector3(-.77,2.44,1.358),.014,TAR)
	_mirror(_add(van.mesh(), "Unit 21").mesh)

func _watcher() -> void:
	# Each form is built in real space. The figure is glimpsed from several angles.
	# Deliberate omission from the mirrored props. Every barrel and pole
	# above the floodline reflects except this one.
	var person := Batch.new()
	var oilskin := Color("#0a1214")
	var black := Color("#070b0d")
	person.rod(Vector3(0.,.60,0.),Vector3(0.,1.13,0.),.269,oilskin,14,.157)
	person.rod(Vector3(0.,1.07,0.),Vector3(0.,1.54,0.),.168,oilskin,14,.211)
	for side in [-1.,1.]:
		var foot := Vector3(side*.126, .037, .017)
		var wrist := Vector3(side*.271, .811, .07)
		var shoulder := Vector3(side*.181, 1.487, 0.)
		person.rod(foot,foot+Vector3.UP*.71,.086,black,8,.098)
		person.rod(wrist,shoulder,.061,black,9,.083)
		person.rod(wrist-Vector3.UP*.149,wrist,.031,black,7,.047)
	person.rod(Vector3(0.,1.50,.0),Vector3(0.,1.62,.0),.212,black,12,.097)
	person.rod(Vector3(.02,1.59,.0),Vector3(.055,1.785,.0),.118,oilskin,12,.141)
	person.rod(Vector3(.055,1.78,.0),Vector3(.067,1.86,.0),.141,oilskin,12,.077)
	var matte := StandardMaterial3D.new()
	matte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matte.vertex_color_use_as_albedo = true
	matte.vertex_color_is_srgb = true
	matte.cull_mode = BaseMaterial3D.CULL_DISABLED
	_figure = _add(person.mesh(), "Spare coat", matte, WATCHER)
	_figure.visible = false

func _rain() -> void:
	var drops := Batch.new()
	for i in range(3150):
		var x := _rand(-17., 13.)
		var z := _rand(-18., -1.95)
		if i % 3 == 0:
			x = _rand(-16., -3.95)
			z = _rand(-5.,8.)
		var p := Vector3(x, .0, z)
		var width := _rand(.0025,.009)
		var direction := Vector3(p.z, 0., -p.x).normalized() * width
		var streak := Vector3(.133,-1.,.018) * _rand(.05,.265)
		var data := Color(_rand(.0,1.), _rand(.0,1.), _rand(.21,.91))
		drops.quad(p-direction, p+direction, p+direction+streak, p-direction+streak, data)
	_spray = _weather("spray")
	_spray.render_priority = -3
	var obj := _add(drops.mesh(), "Downpour", _spray)
	obj.extra_cull_margin = 8.

func _windows() -> void:
	_glass = _weather("glass",true)
	_glass.set_shader_parameter("condensation", GLASS)
	_glass.render_priority = 1
	var north := QuadMesh.new()
	north.size = Vector2(6.72,1.52)
	_add(north, "North glass", _glass, Vector3(0.,1.69,-1.7))
	var west := QuadMesh.new()
	west.size = Vector2(3.02,1.52)
	var obj := _add(west, "West glass", _glass, Vector3(-3.7,1.69,.24))
	obj.rotation.y = PI*.5

## Update from gameplay. "time" is dispatch time in seconds since 23:47.
func sync(state: Dictionary) -> void:
	var now := float(state.get("time",.0))
	var rewound := now < _mission_time - 1.
	if rewound:
		_figure.visible = false
		_witnessed = false
		_reveal_armed = false
		_strike = -1.
		_thunder_delay = -1.
		_next = 17.5
		_set_flash(.0)
	_mission_time = now
	var tension := int(state.get("horror",0))
	if tension < 2:
		_witnessed = false
		_reveal_armed = false
	elif state.get("witnessed",false):
		_witnessed = true
		_reveal_armed = false
	elif (_dread < 2 or rewound) and not _witnessed:
		_reveal_armed = true
		_watched = 0.
	_dread = tension
	_watching = state.get("watching",true)
	_quiet = bool(state.get("silence",false))
	_reduced_flash = bool(state.get("reduced_flashes",false)) or not state.get("flicker",true)

	# Inputs arrive every game frame. Only mutate render objects when a perceptible
	# change occurs. The small quantization also avoids noise near exact save times.
	var intensity := snappedf(clampf(float(state.get("rain",.63)),.0,1.),.001)
	if _storm != intensity:
		_storm = intensity
		for mat: ShaderMaterial in [_water,_spray,_glass,_fir]:
			mat.set_shader_parameter("rain",_storm)
	var power := 1. if state.get("power",true) else .0
	if _electricity != power:
		_electricity = power
		for mat: ShaderMaterial in [_water,_spray]:
			mat.set_shader_parameter("electricity",power)
		for light in _lamps:
			light.visible = power > .5
		for obj in _bulbs:
			obj.visible = power > .5
		for mat in _shimmer:
			mat.set_shader_parameter("strength",power)
	var reflected := power if state.get("lights",true) else .0
	if reflected != _reflected_lights:
		_reflected_lights = reflected
		_glass.set_shader_parameter("electricity",reflected)
	var waterline := snappedf(lerpf(-.446,-.071,clampf(now/2900.,.0,1.)),.0005)
	if waterline != _water_level:
		_water_level = waterline
		_flood.position.y = waterline
		_reflection.set_shader_parameter("waterline",waterline)
		for mirror in _mirrors:
			mirror.position.y = waterline * 2.

func _in_sight() -> bool:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return false
	var eyes := cam.global_position
	var head := WATCHER + Vector3.UP * 1.7
	if eyes.z <= -1.7 or not cam.is_position_in_frustum(head):
		return false
	var frame := get_viewport().get_visible_rect()
	var on_screen := cam.unproject_position(head)
	if not frame.grow_individual(-frame.size.x*.077,-frame.size.y*.094,
			-frame.size.x*.077,-frame.size.y*.193).has_point(on_screen):
		return false
	var p := eyes.lerp(head, (-1.7 - eyes.z)/(head.z - eyes.z))
	if absf(p.x) > 3.28 or p.y < 1.02 or p.y > 2.39:
		return false
	return absf(wrapf(p.x,-.672,.672)) < .587

func _set_flash(intensity: float) -> void:
	var strength := intensity * (.21 if _reduced_flash else 1.)
	_lightning.light_energy = strength * 4.1
	for mat in _weather_materials:
		mat.set_shader_parameter("flash",strength)

## Start a lightning event. Optional sighting is one-shot per visit.
func strike(reveal := false) -> void:
	_strike = .0
	_next = _rand(32.,69.) / (.57 + _storm*.74)
	_thunder_delay = _rand(1.8, 4.7)
	if reveal and not _witnessed:
		_figure.visible = true
		_witnessed = true
		_reveal_armed = false
		witnessed.emit()

func _process(delta: float) -> void:
	_age += delta
	_beacon.set_shader_parameter("strength",smoothstep(.55,.97,sin(_age*2.3)) * 1.77)
	if _quiet:
		if _strike >= .0:
			_set_flash(0.)
			_strike = -1.
			_figure.visible = false
		_thunder_delay = -1.
		return
	if _thunder_delay > .0:
		_thunder_delay -= delta
		if _thunder_delay <= .0:
			thunder.emit()
	_next -= delta
	if _reveal_armed and _strike < .0:
		if _watching and _in_sight():
			_watched += delta
			if _watched > 1.15:
				strike(true)
		else:
			_watched = .0
	if _next <= .0 and _storm > .18:
		strike()
	if _strike >= .0:
		_strike += delta
		# Single broad cloud pulse with one muted secondary return.
		var flash := smoothstep(.0,.099,_strike) * (1. - smoothstep(.11,.82,_strike))
		if not _reduced_flash:
			flash += .31 * maxf(.0, 1.-absf(_strike-.32)*10.)
		_set_flash(flash)
		if _strike > 1.07:
			_figure.visible = false
			_strike = -1.
