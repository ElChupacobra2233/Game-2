extends Node3D
## Exterior seen from Bellwether's north and west windows.
## The skyline, reflected lamp positions and parking lot share one coordinate system.

signal thunder
signal witnessed

const Room = preload("res://world/room.gd")
const Batch = preload("res://storm/batch.gd")
const Apron = preload("res://storm/apron.gd")
const County = preload("res://storm/county.gd")
const Patrol = preload("res://storm/patrol.gd")
const Pane = preload("res://storm/pane.gd")
const Dispatch = preload("res://sim/shift.gd")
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
const LAMP := Vector3(-3.98,5.298,-38.)
const LOT_GAUGE := Vector3(.828, ASPHALT, -5.834)
# The brief sighting must clear the CRT from the chair. The held shot
# later in the shift looks through the western light, closer to the orchard.
const SIGHTING := Vector3(-1.91, ASPHALT, -9.89)
const WATCHER := Vector3(-3.46, ASPHALT, -9.89)

var _rng := RandomNumberGenerator.new()
var _weather_materials: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _bulbs: Array[MeshInstance3D] = []
var _shimmer: Array[ShaderMaterial] = []
var _mirrors: Array[MeshInstance3D] = []
var _coats: Array[ShaderMaterial] = []
var _reflection := ShaderMaterial.new()
var _patrol := Patrol.new()
var _yard := preload("res://storm/yard.gd").new()
var _atmosphere := preload("res://storm/atmosphere.gd").new()
var _scenery := Node3D.new()
var _service_truck: MeshInstance3D
var _jamb := Plane()
var _flood: MeshInstance3D
var _spill: MeshInstance3D
var _drift: ShaderMaterial
var _figure: MeshInstance3D
var _fixed_witness := false
## How much of the held figure the rain lets through, and where that is going.
var _presence := 1.
var _presence_to := 1.
var _presence_over := .0
var _haze: MeshInstance3D
var _lightning: OmniLight3D
var _beacon: ShaderMaterial
var _high_bench: ShaderMaterial
var _traffic := Vector4.ZERO
var _reply := preload("res://storm/reply.gd").new()
var _glass: ShaderMaterial
var _side_glass: ShaderMaterial
var focus := preload("res://storm/focus.gd").new()
var _panes: Array[Pane] = []
var _reflections := true
var _reflection_quality := 0
var _update_glass := true
var _room_lamp := false
var _next_pane := 0
var _return_view: SubViewport
var _spray: ShaderMaterial
var _water: ShaderMaterial
var _fir: ShaderMaterial
var _orchard: ShaderMaterial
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
var _sheet := false
var _thunder_delay := -1.
var _quiet := false
var _reduced_flash := false
var _witnessed := false
var _reveal_armed := false
var _watched := 0.
var _flash := .0
var _window := preload("res://storm/window.gd").new()
var _window_reserved := false
var _watching := true
var _background_clear := true

func _ready() -> void:
	_scenery.name = "Bellwether exterior"
	add_child(_scenery)
	_rng.seed = 199711
	_static_mat.vertex_color_use_as_albedo = true
	_static_mat.vertex_color_is_srgb = true
	_static_mat.roughness = .59
	_static_mat.metallic = .14
	_static_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reflection.shader = preload("res://storm/reflection.gdshader")
	_skyline()
	_forest()
	var row := preload("res://storm/orchard.glb").instantiate()
	_orchard = _weather("orchard",true)
	_coats.append(_orchard)
	_add(row.get_node("AppleRow").mesh,"Winter apples",_orchard)
	row.free()
	# Only the old forked trunks are large enough to carry through the ripples.
	var trunks := Batch.new()
	for p: Vector3 in [Vector3(-8.39,-.68,-11.51),Vector3(-6.79,-.68,-13.12)]:
		var fork := p+Vector3(.03,2.13,.13)
		trunks.rod(p,fork,.156,WOOD,7,.091)
		trunks.rod(fork,fork+Vector3(.16,1.6,.0),.089,WOOD,6,.037)
		trunks.rod(fork,fork+Vector3(.71,1.21,-.18),.071,WOOD,6,.03)
	_mirror(trunks.mesh())
	_tower()
	_parking_lot()
	_vehicle()
	var reserve := County.new()
	var lamps := reserve.build(self)
	_yard.build(self)
	_drift = _weather("flotsam",true)
	_spill = _add(preload("res://storm/flotsam.gd").new().make(),"Orchard drift",_drift)
	_watcher()
	_rain()
	_windows()
	_window.build(self,lamps,reserve.corner)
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
	if name_ in ["sky","valley","fir","groundmist","water"]:
		_atmosphere.reflect_flash(mat)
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
	_scenery.add_child(obj)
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
	light.layers |= focus.YARD	# Both cameras that draw the yard need it.
	add_child(light)
	return light

func _skyline() -> void:
	var sky := SphereMesh.new()
	sky.radius = 192.
	sky.height = 384.
	sky.radial_segments = 32
	sky.rings = 12
	var overcast := _weather("sky", true)
	overcast.render_priority = -20
	_add(sky, "November", overcast)
	_atmosphere.build(self)
	# Cylindrical angular relief over the real, nearer fir stands.
	var mountains := Batch.new()
	var relief := _weather("valley",true)
	relief.set_shader_parameter("relief",preload("res://storm/relief.png"))
	for i in range(256):
		var a := TAU*i/256.-PI
		var b := a+TAU/256.
		var p := Vector3(sin(a)*127.,.0,-cos(a)*127.)
		var q := Vector3(sin(b)*127.,.0,-cos(b)*127.)
		var up := Vector3.UP*58.42
		var down := Vector3.DOWN*10.795
		mountains.quad(p+up,q+up,q+down,p+down,Color.WHITE,i/256.,(i+1)/256.)
		# A second, softer rim lies across the pass to the east. Use the
		# reverse slope of the range, with its own depth and atmosphere.
		if absf(a)<.81:
			var near := p*(151./127.)
			var far := q*(151./127.)
			var west := Vector3.UP*151.*(.321+.139*exp(-.5*pow((a-.184)*8.,2.)))
			var east := Vector3.UP*151.*(.321+.139*exp(-.5*pow((b-.184)*8.,2.)))
			var low := Vector3.DOWN*13.1
			mountains.quad(near+west,far+east,far+low,near+low,Color.BLACK,
					.688-.61*i/256.,.688-.61*(i+1)/256.)
	_add(mountains.mesh(), "Cascade foothills", relief)

func _headland(trees: Batch, grove: Batch) -> void:
	# Deep timber on the high bench. Keep a notch under the relay site and
	# irregular gaps for the passing veils of fog.
	var backup := _rng.state
	_rng.seed = 2947116
	for row in range(4):
		var count := 83+row*39
		for i in count:
			var a := lerpf(-1.045,1.037,(i+_rand(-.48,.48))/count)
			var r := 83.4+row*9.73+_rand(-1.54,1.54)
			var brow := .11+.022*sin(a*14.7-.3)+.024*cos(a*8.62+row*1.4)
			brow += row*.021+.023*_rand(-1.,1.)
			brow -= .027*exp(-.5*pow((a-.184)*14.,2.))
			if row==0:
				brow = .126+.025*cos(a*15.+1.67)+.008*sin(a*49.)+_rand(-.028,.021)
				brow += .022*exp(-.5*pow((a+.117)*23.,2.))
				brow += .029*exp(-.5*pow((a-.31)*17.,2.))
			brow -= .033*row/3.
			var base := _rand(-.61,.51)+row*1.12
			var origin := Vector3(sin(a)*r,base,-cos(a)*r)
			var tall := maxf(4.,brow*r+1.48-base)
			var side := Vector3(cos(a),.0,sin(a))*_rand(.112,.167)*tall
			var tip := origin+Vector3(_rand(-.44,.39),tall,.0)
			var u := ((i+row)%4)*.25
			var swap := row%2==1
			trees.quad(tip-side,tip+side,origin+side,origin-side,Color.WHITE,
					u+.25 if swap else u,u if swap else u+.25)
			if tall>9. and row<1:
				grove.rod(origin,tip.lerp(origin,.59),.175,WOOD,5,.071)
	# A band of small trees marks the far bank beneath the snow line. The
	# sawtooth should still read in silhouette through a wet pane.
	var shelf := Batch.new()
	for bank in [0,1]:
		var previous := Vector3.ZERO
		for i in range(248):
			var a := lerpf(-1.04,1.03,i/247.)
			var r := 92.1 if bank==0 else 122.1
			var angle := .071+.014*cos(a*14.3)+.003*sin(a*52.) if bank==0 else .177+.014*cos(a*19.)-.007*cos(a*38.)
			angle -= .026*exp(-.5*pow((a-.187)*17.,2.))
			if bank==1:
				angle += .021*exp(-.5*pow((a+.284)*16.,2.))
				angle += .012*exp(-.5*pow((a+.133)*19.,2.))
				angle += .007*cos(a*35.+.71)+.003*cos(a*68.+.86)
			var point := Vector3(sin(a)*r,1.3+r*angle,-cos(a)*r)
			var roots := Vector3(sin(a)*(r-1.78),point.y-.18,-cos(a)*(r-1.78))
			if i:
				shelf.quad(previous,point,Vector3(point.x,-2.,point.z),
						Vector3(previous.x,-2.,previous.z),Color.WHITE)
			previous = point
			for j in range(3):
				var off := Vector3(cos(a),.0,sin(a))*r*.00838*(j+_rand(-.2,.2))/3.
				var top := roots+off+Vector3.UP*_rand(.51,1.63)
				var foot := roots+off-Vector3.UP*1.68
				var side := Vector3(cos(a),.0,sin(a))*_rand(.315,.531)
				var u := (i%4)*.25
				trees.quad(top-side,top+side,foot+side,foot-side,Color.WHITE,u,u+.25)
	# The relay rises behind a timbered spur. Keep the test pair
	# and the aviation lamps above the tree line.
	var saved := _rng.state
	var previous := Vector3.ZERO
	for i in range(204):
		var a := lerpf(-.422,.714,i/203.)
		var r := 99.8
		var line := .187+.011*cos((a-.302)*23.)+.005*sin(a*38.)
		line -= .006*exp(-.5*pow((a-.204)*27.,2.))
		line += .003*sin(a*78.)+.002*sin(a*133.)
		line *= smoothstep(-.422,.104,a)*(1.-smoothstep(.395,.714,a))
		var foot := Vector3(sin(a)*r,1.07+r*line,-cos(a)*r)
		if i:
			shelf.quad(previous,foot,Vector3(foot.x,-2.,foot.z),
					Vector3(previous.x,-2.,previous.z),Color.BLUE)
		previous = foot
		for j in range(2):
			var side := Vector3(cos(a),.0,sin(a))
			var root := foot+side*_rand(-.251,.223)+Vector3(sin(a),-.21,-cos(a))*.41
			var tip := root+Vector3.UP*_rand(.68,1.73)
			var spread := side*_rand(.28,.41)
			var base := root-Vector3.UP*1.34
			var u := ((i+j)%4)*.25
			trees.quad(tip-spread,tip+spread,base+spread,base-spread,Color.BLUE,u,u+.25)
	_rng.state = saved
	# Scattered hemlocks on the near bank break the horizon in small
	# families, with gaps over the bridge road and both tower beacons.
	for family in [[-.486,.141],[-.342,.149],[-.278,.116],[-.169,.173],
			[-.131,.148],[-.044,.131],[.061,.111],[.146,.143],[.249,.156],[.314,.176],[.421,.128]]:
		var n := _rng.randi_range(2,5)
		for i in n:
			var a: float = family[0]+i*_rand(.008,.017)
			var r := _rand(80.725,82.316)
			var h: float = (family[1] if i==0 else family[1]*_rand(.577,.864))*r+1.241
			var root := Vector3(sin(a)*r,-.64,-cos(a)*r)
			var tip := root+Vector3(_rand(-.29,.37),h,.0)
			var width := Vector3(cos(a),.0,sin(a))*h*_rand(.097,.179)
			var u := _rng.randi_range(0,3)*.25
			trees.quad(tip-width,tip+width,root+width,root-width,Color.WHITE,u,u+.25)
			grove.rod(root,root.lerp(tip,.521),.142,WOOD,6,.059)
	_high_bench = _weather("timber",true)
	_add(shelf.mesh(),"High bench",_high_bench)
	_rng.state = backup

func _forest() -> void:
	var trees := Batch.new()
	var grove := Batch.new()
	_headland(trees,grove)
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
			origin = Patrol.clear_lane(origin)
			origin.y = _rand(-1.25, 1.17)
			var side := Vector3(cos(a), 0., sin(a)) * tall * _rand(.125,.22)
			var tip := origin + Vector3(_rand(-.44,.40), tall, .0)
			var u := (index % 4) * .25
			if absf(a)<.886:
				index += 1
				continue
			trees.quad(tip-side, tip+side, origin+side, origin-side, Color.WHITE,u,u+.25)
			if row == 0 and tall > 8.:
				grove.rod(origin, tip.lerp(origin,.49), .157, WOOD, 5, .042)
			index += 1
	# Southern arc. Keep a separate seed so the skyline seen from the desk
	# stays identical when laying out the service yard.
	var backup := _rng.state
	_rng.seed = 5646
	for row in range(4):
		for i in range(48):
			var a := lerpf(1.45,3.78,(i+_rand(-.62,.62))/48.)
			var r := 24.5 + row*9.3 + _rand(-2.,2.)
			var root := Vector3(sin(a)*r,_rand(-1.21,.83),-cos(a)*r)
			var tall := _rand(9.,21.)+row*2.
			var width := Vector3(cos(a),0.,sin(a))*tall*_rand(.127,.205)
			var top := root+Vector3.UP*tall
			var u := (i%4)*.25
			trees.quad(top-width,top+width,root+width,root-width,Color.WHITE,u,u+.25)
	_rng.state = backup
	# Set the treeline on an uneven alluvial bank with brush at its foot.
	var bank := Batch.new()
	var previous: Array[Vector3] = []
	for i in range(331):
		var a := -2.65 + TAU * i / 330.
		var facing := Vector3(sin(a),0.,-cos(a))
		var r := 19.72 + .47*sin(a*4.) + .21*cos(a*11.)
		var top := _rand(.32,.88) + .28 * sin(a*9.)
		r += 62.7*(1.-smoothstep(.71,1.18,absf(wrapf(a,-PI,PI))))
		var current: Array[Vector3] = [
			facing * (r-.83) + Vector3.DOWN*.67,
			facing * (r+.55) + Vector3.UP * top,
			facing * (r+3.2) + Vector3.UP * (top+_rand(-.24,.34)),
			facing * (r+15.) + Vector3.UP * (top+.58)]
		for j in current.size():
			if current[j].z < -15.:
				current[j].y = minf(current[j].y,Patrol.PAVEMENT-.061)
		if i > 0:
			for j in range(3):
				bank.quad(previous[j],current[j],current[j+1],previous[j+1], Color.WHITE)
		previous = current
		var shrub := facing * (r+_rand(.21,3.51)) + Vector3.UP*(top-.47)
		shrub = Patrol.clear_lane(shrub)
		var width := Vector3(cos(a),0.,sin(a))*_rand(.39,1.02)
		var tip := shrub + Vector3.UP * _rand(.84,2.24)
		var u := (i%4)*.25
		trees.quad(tip-width,tip+width,shrub+width,shrub-width,Color.WHITE,u,u+.25)
	_add(bank.mesh(),"Drainage channel",_weather("bank",true))
	_fir = _weather("fir")
	_fir.set_shader_parameter("tree", FIR)
	_fir.set_shader_parameter("valley",true)
	_add(trees.mesh(), "Second growth", _fir)
	_add(grove.mesh(), "Wet bark",_weather("timber",true))

func _tower() -> void:
	var tower := Batch.new()
	var center := Vector3(21.64,5.85,-101.15)
	var base_width := 1.98
	var prev: Array[Vector3] = []
	for i in range(19):
		var ring: Array[Vector3] = []
		for j in range(3):
			var a := (j+.21)*TAU/3.
			var p := center + Vector3.UP*i*1.12 + Vector3(cos(a),0.,sin(a))*(base_width-i*.089)
			ring.append(p)
		var coat := Color("#96493a") if (i/3)%2 == 0 else ZINC
		for j in range(3):
			var n := (j+1)%3
			tower.bar(ring[j],ring[n],.059,coat)
			if i > 0:
				tower.bar(prev[j],ring[j],.082,coat)
				tower.bar(prev[j],ring[n],.049,coat)
				if i == 12:
					var anchor := center + (ring[j]-center) * 19.
					anchor.y = -.48
					tower.bar(ring[j],anchor,.039,IRON)
		prev = ring
	var top := center + Vector3.UP*20.16
	tower.rod(top,top+Vector3.UP*2.,.079,ZINC)
	for i in [-1.,1.]:
		tower.bar(top+Vector3.DOWN*1.4, top+Vector3(i*.643,-1.4,0.),.062,ZINC)
		tower.box(top+Vector3(i*.734,-1.34,0.), Vector3(.134,.817,.175), PAINT)
	tower.rod(top+Vector3(0,-6.,0.),top+Vector3(-.927,-6.,.51),.34,PAINT,12,.461)
	_reply.mount_tower(self,tower,top)
	# The aircraft marker and the white manual test circuit are separate.
	var signals := Batch.new()
	for sign_ in [-1.,1.]:
		var crown := top+Vector3(sign_*.256,2.15,.217)
		var shoulder := top+Vector3(sign_*.593,-1.57,.743)
		tower.bar(top+Vector3.UP*2.,crown,.08,TAR)
		tower.bar(top+Vector3.DOWN*1.57,shoulder,.086,TAR)
		for light in [crown,shoulder]:
			var p: Vector3 = light+Vector3.BACK*.14
			var scale_ := 2.051 if light==crown else 1.45
			var weight := 1. if light==crown else .76
			tower.rod(light-Vector3.UP*.074,light+Vector3.UP*.143,.112,TAR,10)
			var dx := Vector3.RIGHT*scale_
			var dy := Vector3.UP*scale_
			signals.quad(p-dx+dy,p+dx+dy,p+dx-dy,p-dx-dy,Color(weight,.0,.0))
	var steel := _weather("timber",true)
	steel.set_shader_parameter("relay",true)
	_add(tower.mesh(), "County relay 4",steel)
	_beacon = _weather("redline")
	_beacon.render_priority = -1
	_add(signals.mesh(),"Aviation lights",_beacon)
	_poles()

func _poles() -> void:
	var lines := Batch.new()
	var submerged := Batch.new()
	var run := [Vector3(-36.,-.65,4.),Vector3(-17.,-.65,-10.7),
		Vector3(-20.8,-.65,-20.7),Vector3(22.12,-.65,-20.5),Vector3(29.,-.65,-17.1)]
	var prev := Vector3.ZERO
	for point: Vector3 in run:
		var top := point + Vector3.UP*6.38
		lines.rod(point,top,.168,WOOD,10,.106)
		submerged.bar(point,point+Vector3.UP*3.9,.26,WOOD)
		lines.box(top-Vector3.UP*.33,Vector3(.15,.15,1.82),WOOD)
		for d in [-.76,0.,.76]:
			var p := top + Vector3(0.,-.13,d)
			lines.rod(p-Vector3.UP*.15,p,.075,TAR)
			lines.rod(p-Vector3.UP*.085,p-Vector3.UP*.024,.108,IRON)
			if prev != Vector3.ZERO and prev.x*point.x>0.:
				lines.cable(prev+Vector3(0.,-.13,d),p,.57,.023,TAR,16)
		if prev != Vector3.ZERO and prev.x*point.x>0.:
			lines.cable(prev-Vector3.UP*1.3,top-Vector3.UP*1.3,.83,.046,TAR,16)
			lines.cable(prev-Vector3.UP*1.44,top-Vector3.UP*1.55,1.12,.028,TAR,16)
		if top.x > -10.:
			var p := top + Vector3(.0,-1.03,.42)
			lines.rod(p-Vector3.UP*.5,p+Vector3.UP*.4,.27,ZINC,12)
			lines.rod(p+Vector3.UP*.32,p+Vector3.UP*.42,.29,IRON,12)
			lines.cable(p+Vector3.UP*.39,top,.22,.026,TAR)
		prev = top
	_add(lines.mesh(), "Cedar poles")
	_mirror(submerged.mesh())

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
	var bent := pos==LAMP
	if bent:
		var elbow := bend-Vector3.UP*.84
		batch.rod(bottom,elbow,.084,ZINC,10,.071)
		var previous := elbow
		for i in range(1,8):
			var x := i/7.
			var next := elbow.lerp(bend,x).lerp(bend.lerp(bend+direction*.912,x),x)
			batch.rod(previous,next,.067,ZINC,10)
			previous = next
		batch.rod(previous,bend+direction*1.39,.061,IRON,10)
		batch.rod(pos+Vector3.UP*.051,pos+Vector3.UP*.127,.33,IRON,16,.319)
		batch.rod(pos+Vector3.UP*.127,pos+Vector3.UP*.236,.319,TAR,16,.16)
		batch.rod(pos+Vector3.UP*.236,pos+Vector3.UP*.252,.16,TAR,16,.044)
	else:
		batch.rod(bottom,bend,.12,IRON,10,.057)
		batch.rod(bend-Vector3.UP*.5,bend+direction*.72,.042,IRON)
		batch.rod(bend,bend+direction*1.36,.059,IRON)
		batch.box(pos+Vector3.UP*.128,Vector3(.41,.18,.61),IRON,Basis(Vector3.UP,angle))
		batch.box(pos+Vector3.UP*.23,Vector3(.29,.061,.48),TAR,Basis(Vector3.UP,angle))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("fff2c9") if bent else tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 2.41 if bent else 1.55
	if bent:
		mat.disable_fog = true
	var cover := BoxMesh.new()
	cover.size = Vector3(.36,.098,.55)
	var lens := SphereMesh.new()
	lens.radius = .287
	lens.height = .239
	lens.radial_segments = 18
	lens.rings = 9
	var lens_pos := pos+Vector3(.0,-.036,.081) if bent else pos
	var bulb := _add(lens if bent else cover, "Refractor", mat, lens_pos)
	bulb.rotation.y = angle
	_bulbs.append(bulb)
	_shimmer.append(_glow(lens_pos-Vector3.UP*.041,tint, 5.26 if bent else 4.6))
	if bent:
		var inner := _glow(lens_pos+Vector3(.0,-.028,.341),Color("ff8327"),2.136)
		inner.set_shader_parameter("lens_type",2)
		_shimmer.append(inner)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://storm/mist.gdshader")
	mist.set_shader_parameter("tint",tint)
	mist.set_shader_parameter("weather",WEATHER)
	mist.set_shader_parameter("sodium",bent)
	mist.render_priority = -2
	var veil := QuadMesh.new()
	veil.size = Vector2(12.7,6.08) if bent else Vector2(6.5,4.4)
	_add(veil,"Light shaft", mist, pos - Vector3.UP*veil.size.y*.5)
	_shimmer.append(mist)
	var lamp := _light("Yard light",pos-Vector3.UP*.21,tint,2.77,9.7)
	lamp.light_cull_mask = 2
	lamp.omni_attenuation = .78
	_lamps.append(lamp)

func _parking_lot() -> void:
	var park := Batch.new()
	Patrol.road(park)
	preload("res://storm/staff.gd").new().mount(park,LOT_GAUGE,.054)
	_lamp(park, LAMP, Color("ff7732"), 1.23)
	_lamp(park, Vector3(-13.,3.8,3.65), SODIUM, 2.42)
	_lamp(park, Vector3(15.6,4.2,-12.), MERCURY, -1.27)
	# Crash barrier at the edge of the drainage channel.
	for i in range(16):
		var a := Vector3(-40.+2.21*i,ASPHALT,-58.6)
		park.bar(a,a+Vector3.UP*.96,.125,IRON)
		park.box(a+Vector3(1.09,.74,0),Vector3(2.27,.23,.046), ZINC)
		park.box(a+Vector3(1.09,.82,.02),Vector3(2.27,.045,.054), PAINT)
		if i%2 == 1:
			park.box(a+Vector3(0,.85,.067),Vector3(.17,.105,.042), OCHRE)
	Apron.mark(park,ASPHALT)
	for x in [-14.4,-12.6,-8.,-6.2,-4.4]:
		var p := Vector3(x,ASPHALT,-49.28)
		var cap := p+Vector3.UP*2.45
		park.rod(p,cap,.093,TAR,8)
		park.rod(cap-Vector3.UP*.21,cap,.096,OCHRE,8)
		for h in [.0,.51]:
			park.box(cap+Vector3(.88,-h,.0),Vector3(1.83,.143,.139),ZINC)
	# Road works marking the drainage ditch.
	preload("res://storm/drums.gd").new().build(park,ASPHALT)
	for side in [-1.,1.]:
		var top := Vector3(-11.+side*.88,.57,-.97)
		for s in [-1.,1.]:
			park.bar(top,top+Vector3(s*.47,-1.2,0.),.08,IRON)
	park.box(Vector3(-11.0,.4,-.97),Vector3(2.53,.28,.11),PAINT)
	for i in range(8):
		park.box(Vector3(-12.04+i*.3,.4,-.90),Vector3(.163,.29,.05),OCHRE,Basis(Vector3.BACK,.42))
	var coating := _weather("service",true)
	coating.set_shader_parameter("reflector_gain",.24)
	_coats.append(coating)
	_mirror(_add(park.mesh(),"County works",coating).mesh)
	var apron := PlaneMesh.new()
	apron.size = Vector2(204.,194.)
	_water = _weather("water",true)
	_water.render_priority = -9
	Apron.contact(_water)
	_flood = _add(apron, "High water", _water, Vector3(.0,-.42,-14.))

func _vehicle() -> void:
	var van := preload("res://storm/rescue.glb").instantiate()
	van.name = "County radio service"
	van.transform = Transform3D(Basis(Vector3.UP,-.973),Vector3(7.81, ASPHALT, -5.92))
	_scenery.add_child(van)
	var truck: MeshInstance3D = van.get_node("RadioTruck")
	_service_truck = truck
	truck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	truck.layers = 2
	for i in truck.mesh.get_surface_count():
		var label := truck.mesh.surface_get_material(i).resource_name
		var paint := _weather("windshield" if label=="Glass" else "unit",true)
		paint.set_shader_parameter("condensation",GLASS)
		if label=="Glass":
			paint.set_shader_parameter("traces",preload("res://storm/traces.png"))
			paint.set_shader_parameter("forest",FIR)
			paint.render_priority = -4
		else:
			paint.set_shader_parameter("stencils",preload("res://storm/motor_pool.png"))
			paint.set_shader_parameter("stencilled",label=="Stencils")
		truck.set_surface_override_material(i,paint)
		_coats.append(paint)

	# Only the overall body shape is discernible in the water.
	var shell := Batch.new()
	shell.local = van.transform
	shell.box(Vector3(0.,.802,-.01),Vector3(1.88,.747,4.68),PAINT)
	shell.box(Vector3(0.,1.40,-.724),Vector3(1.76,.63,3.06),TAR)
	shell.box(Vector3(0.,1.808,.159),Vector3(1.46,.225,.26),IRON)
	for z in [-1.425,1.425]:
		shell.rod(Vector3(-.98,.383,z),Vector3(.98,.383,z),.389,TAR,12)
	_mirror(shell.mesh())

func _watcher() -> void:
	# The handset's cord continues into the flood. Every barrel and pole casts
	# a reflection, but the coat has no underwater proxy.
	var coat := preload("res://storm/watcher.gd").new().make()
	_figure = _add(coat, "Spare coat", _weather("oilskin"), SIGHTING)
	_figure.material_override.render_priority = -5
	_figure.rotation.y = .178
	_figure.visible = false
	var backlight := ShaderMaterial.new()
	backlight.shader = preload("res://storm/backlight.gdshader")
	backlight.set_shader_parameter("weather",WEATHER)
	backlight.render_priority = -6
	var mist := QuadMesh.new()
	mist.size = Vector2(3.66,3.46)
	_haze = _add(mist,"Mist behind the caller",backlight,SIGHTING+Vector3(-.098,1.34,-.616))
	_haze.visible = false

## Hold the coat in the lot without consuming an incidental lightning sighting.
## The caller controls duration. No sound, flash, or state-change signal is sent.
## With a time in seconds the rain thins in front of it instead of a cut.
func set_witness(on: bool, place := WATCHER, over := .0) -> void:
	if on:
		_presence_to = 1.
		_presence_over = over
	if _fixed_witness == on:
		return
	_fixed_witness = on
	var near := not on or place == SIGHTING
	_figure.position = place if on else SIGHTING
	_figure.rotation.y = .178 if near else .29
	_haze.position = _figure.position+Vector3(-.098 if near else -.19,1.34,-.616)
	_figure.material_override.set_shader_parameter("held",on)
	_presence = .0 if on and over > .0 else 1.
	_show_witness(on)

## Let the rain close over the held figure again.
func release_witness(over: float) -> void:
	_presence_to = .0
	_presence_over = over

func _show_witness(on: bool) -> void:
	_haze.visible = on
	_figure.visible = on
	var held := smoothstep(.0,1.,_presence)
	_haze.material_override.set_shader_parameter("strength",held if _fixed_witness else .117)
	_figure.material_override.set_shader_parameter("presence",held if _fixed_witness else .0)
	var p := _figure.position
	var standing := on and (not _fixed_witness or held > .5)
	var contact := Vector4(p.x,p.z,_figure.rotation.y,p.y) if standing else Vector4.ZERO
	_water.set_shader_parameter("caller",contact)

func _ease_witness(delta: float) -> void:
	if not _fixed_witness or _presence == _presence_to:
		return
	_presence = move_toward(_presence,_presence_to,delta/maxf(_presence_over,.001))
	if _presence <= .0 and _presence_to <= .0:
		set_witness(false)
	else:
		_show_witness(true)

func _rain() -> void:
	var drops := Batch.new()
	for i in range(4360):
		var x := _rand(-17., 13.)
		var z := _rand(-18., -1.95)
		if i % 3 == 0:
			x = _rand(-16., -3.95)
			z = _rand(-5.,8.)
		if i >= 3150:
			x = _rand(-9.,10.)
			z = _rand(10.48,20.)
		var p := Vector3(x, .0, z)
		var width := _rand(.0025,.009)
		var direction := Vector3(p.z, 0., -p.x).normalized() * width
		var streak := Vector3(.133,-1.,.018) * _rand(.05,.265)
		var data := Color(_rand(.0,1.), _rand(.0,1.), _rand(.21,.91))
		drops.quad(p-direction, p+direction, p+direction+streak, p-direction+streak, data)
	# A second column of rain catches the lamp long before it reaches
	# the apron. Match the projected width of drops at that distance.
	for i in range(2832):
		var p := Vector3(LAMP.x+_rand(-4.1,4.3),.0,LAMP.z+_rand(-3.61,3.82))
		var side := Vector3.RIGHT*_rand(.014,.032)
		var streak := Vector3(.159,-1.,.034)*_rand(.032,.167)
		var data := Color(_rand(.0,1.),_rand(.0,1.),_rand(.15,.87))
		drops.quad(p-side,p+side,p+side+streak,p-side+streak,data)
	# Raindrop impacts along the distant waterline are too small for
	# individual mesh rings. Keep them in the existing rain draw.
	var backup := _rng.state
	_rng.seed = 1170623
	for i in range(2472):
		var d := _rand(18.,59.)
		var x := _rand(-.75,.714)*d
		if i>2146:
			x = _rand(-.194,-.024)*d
		var point := Vector3(x,.0,-d)
		var side := Vector3.RIGHT*_rand(.00091,.00214)*d
		var arc := Vector3.UP*_rand(.00103,.00291)*d
		var seed_ := Color(_rand(.0,1.),_rand(.0,1.),_rand(.136,.99),.0)
		drops.quad(point-side+arc,point+side+arc,point+side,point-side,seed_)
	_rng.state = backup
	_spray = _weather("spray")
	_spray.render_priority = -3
	var obj := _add(drops.mesh(), "Downpour", _spray)
	obj.extra_cull_margin = 8.

func _windows() -> void:
	_glass = _weather("glass",true)
	_glass.set_shader_parameter("runoff",preload("res://storm/runoff.png"))
	_glass.set_shader_parameter("lamp",LAMP)
	_glass.set_shader_parameter("traces",preload("res://storm/traces.png"))
	_glass.render_priority = 1
	var north := QuadMesh.new()
	north.size = Vector2(3.31,1.358)
	var pane := _add(north,"North glass",_glass,Vector3(-.46,1.501,-1.7))
	_panes.append(Pane.new(self,pane,north.size.x))
	# Join the eastern jamb to the far, left corner of the truck's
	# axis-aligned bounds. From beyond this plane, even that corner
	# projects onto solid wall. Give the frame five centimetres of slack.
	var edge := pane.global_position + Vector3.RIGHT*(.5*north.size.x+.05)
	var bounds := _service_truck.global_transform*_service_truck.get_aabb()
	var span := bounds.position-edge
	if span.x>.0 and span.z<.0:
		_jamb = Plane(Vector3(-span.z,.0,span.x).normalized(),edge)
	_side_glass = _glass.duplicate()
	_weather_materials.append(_side_glass)
	var west := QuadMesh.new()
	west.size = Vector2(3.02,1.52)
	var obj := _add(west, "West glass", _side_glass, Vector3(-3.7,1.69,.24))
	obj.rotation.y = PI*.5
	_panes.append(Pane.new(self,obj,west.size.x))
	focus.bind([pane,obj],func() -> bool: return _scenery.visible and _panes.any(func(p) -> bool: return p.in_frame))
	add_child(focus)

func _lot_height(state: Dictionary, now: float) -> float:
	var context: Dictionary = state.get("context",{})
	if not context.has("water"):
		# The short shift has no modeled river beyond its first evacuation.
		return lerpf(-.446,-.071,clampf(now/2900.,.0,1.))
	# The foundation is on higher ground. River stage drives the shallow
	# backing-up of the road ditch, not a metre-for-metre rise indoors.
	var stage := float(context.water)
	var lot := lerpf(-.446,-.019,clampf(inverse_lerp(2.10,7.86,stage),.0,1.))
	# On the falling limb the ditch drains. Expose the third yellow nosing
	# by June's last report. Derive it from the gauge on every seek/reload.
	if now >= 12315.:
		lot = lerpf(lot,-.432,smoothstep(.0,.80,7.86-stage))
	return lot

## New shifts and explicit restores need this even at the same clock stamp.
## Clear pending transients before the authoritative state is synchronized.
func reset_timeline() -> void:
	if not _figure:
		return
	set_witness(false)
	_show_witness(false)
	_witnessed = false
	_reveal_armed = false
	_watched = .0
	_dread = 0
	_strike = -1.
	_sheet = false
	_thunder_delay = -1.
	_next = 17.5
	_mission_time = .0
	_window_reserved = false
	_background_clear = true
	_window.sync({},false)
	_patrol.sync(self,{},.0,false)
	_move_traffic(Vector4.ZERO)
	_yard.payphone(false,false)
	_reply.sync({})
	_atmosphere.reset()
	_set_flash(.0)
	_next_pane = 0
	for pane in _panes:
		pane.invalidate()

# The cut comes into view between two stands of fir. Passenger lamps and
# rescue lights reach the glass even on battery. No local timeline to save:
# seek to the positions on the present road, never to the forecast.
static func ridge_traffic(state: Dictionary, now: float, reduced: bool) -> Vector4:
	const ENTER := Dispatch.BUS+Dispatch.LEAD
	const EXIT := Dispatch.MEDIC+Dispatch.LEAD
	if now<ENTER or now>=EXIT or state.get("chapter",1)!=1 or state.get("title",false):
		return Vector4.ZERO
	var units: Dictionary = state.get("vehicles",{})
	var bus := .0
	var medic := .0
	var age := now-ENTER
	var gain := smoothstep(0.,8.,age)*(1.-smoothstep(EXIT-18.,EXIT,now))
	if units.get("Bus 7","")=="Ridge Cut":
		bus = 10.8+2.56*smoothstep(.0,82.,age)+1.86*smoothstep(137.,344.,age)
		if units.get("Medic 3","")=="blocked":
			# Reach his bumper and keep the same gap for the rest of the climb.
			medic = lerpf(1.4,bus-3.87,smoothstep(.0,54.,age))
	elif units.get("Medic 3","")=="Ridge Cut":
		var remaining := float(state.get("context",{}).get("medic_eta",-1.))-now
		if remaining>40. and remaining<123.:
			medic = lerpf(18.,1.4,(remaining-40.)/83.)
			gain *= smoothstep(40.,49.,remaining)*(1.-smoothstep(114.,123.,remaining))
	if bus==.0 and medic==.0:
		return Vector4.ZERO
	var rotor := .67 if reduced or medic==.0 else .67+.26*cos(age*TAU*.813)
	return Vector4(bus,medic,gain,rotor)

func _move_traffic(lights: Vector4) -> void:
	if _traffic!=lights:
		_traffic = lights
		_high_bench.set_shader_parameter("traffic",lights)

## Update from gameplay. "time" is dispatch time in seconds since 23:47.
func sync(state: Dictionary) -> void:
	var now := float(state.get("time",.0))
	var rewound := now < _mission_time - 1.
	if rewound:
		reset_timeline()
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
	_watching = state.get("watching",true) and not state.get("enlarged",false)
	_background_clear = state.get("background_clear",true)
	_reflections = state.get("reflections",true)
	focus.allowed = state.get("focus",true)
	_reflection_quality = clampi(int(state.get("reflection_quality",0)),0,1)
	_update_glass = _watching or state.get("title",false)
	var lamp: bool = state.get("lamp",false) and state.get("power",true)
	if lamp!=_room_lamp:
		_room_lamp = lamp
		_glass.set_shader_parameter("task_light",lamp)
	_quiet = bool(state.get("silence",false))
	_reduced_flash = bool(state.get("reduced_flashes",false)) or not state.get("flicker",true)
	# On a hurried clock a turning lamp would flicker. Hold those steady too.
	var steady := _reduced_flash or bool(state.get("hurried",false))
	_patrol.sync(self,state,now,steady)
	_move_traffic(ridge_traffic(state,now,steady))
	_yard.payphone(bool(state.get("payphone",false)),_reduced_flash)
	var context: Dictionary = state.get("context",{})
	_reply.sync(context.get("flags",{}))
	_yard.booth.sync(context,now)

	# Inputs arrive every game frame. Only mutate render objects when a perceptible
	# change occurs. The small quantization also avoids noise near exact save times.
	var intensity := snappedf(clampf(float(state.get("rain",.63)),.0,1.),.001)
	if _storm != intensity:
		_storm = intensity
		for mat: ShaderMaterial in [_water,_spray,_glass,_side_glass,_fir,_orchard,_drift]:
			mat.set_shader_parameter("rain",_storm)
	var power := 1. if state.get("power",true) else .0
	_atmosphere.weather(_storm,power)
	if _electricity != power:
		_electricity = power
		_glass.set_shader_parameter("street_power",power)
		_side_glass.set_shader_parameter("street_power",power)
		for mat: ShaderMaterial in [_water,_spray]:
			mat.set_shader_parameter("electricity",power)
		for paint in _coats:
			paint.set_shader_parameter("electricity",power)
		for light in _lamps:
			light.visible = power > .5
		for obj in _bulbs:
			obj.visible = power > .5
		for mat in _shimmer:
			mat.set_shader_parameter("strength",power)
	# No independent incident timer. A director seek supplies the same cue
	# on either side of a save and can withdraw it on any frame.
	var cue: Dictionary = state.get("window_cue",{})
	var allowed := not cue.is_empty() and _window.valid(cue) and approach_clear(state)
	_window_reserved = bool(state.get("reserve_window",false)) or allowed
	if _window_reserved or not _background_clear:
		_watched = .0
	if allowed or _window.gain>.0 or _window.spill.visible:
		_window.sync(cue if allowed else {},_reduced_flash)
	var reflected := power if state.get("lights",true) else .0
	if reflected != _reflected_lights:
		_reflected_lights = reflected
		_glass.set_shader_parameter("electricity",reflected)
		_side_glass.set_shader_parameter("electricity",reflected)
	var waterline := snappedf(_lot_height(state,now),.0005)
	if waterline != _water_level:
		_water_level = waterline
		_flood.position.y = waterline
		_spill.position.y = waterline
		_reflection.set_shader_parameter("waterline",waterline)
		_spray.set_shader_parameter("waterline",waterline)
		_figure.material_override.set_shader_parameter("waterline",waterline)
		for mirror in _mirrors:
			mirror.position.y = waterline * 2.

## Actual visibility of the parked car from the desk or an inspection
## position. Each sample must clear the sash, sill and overhanging shade.
## This only observes the camera. The director owns player intent and timing.
func valley_view(cam: Camera3D) -> bool:
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return false
	var eye := cam.global_position
	if eye.z<=-1.7 or eye.z>4. or eye.y<.82 or absf(eye.x)>3.64:
		return false
	var aperture := cam.get_viewport().get_visible_rect()
	var inner := aperture.grow_individual(-aperture.size.x*.071,-aperture.size.y*.163,
			-aperture.size.x*.071,-aperture.size.y*.124)
	var body := County.frame()
	var count := 0
	for point: Vector3 in [Vector3(.34,1.46,-.26),Vector3(.97,.981,.29),
			Vector3(.89,.83,1.943),County.STOP]:
		var p := body*point
		if not cam.is_position_in_frustum(p) or not inner.has_point(cam.unproject_position(p)):
			continue
		var glass := eye.lerp(p,(-1.70-eye.z)/(p.z-eye.z))
		if glass.x< -2.058 or glass.x>1.14 or glass.y<.88 or glass.y>2.12:
			continue
		if absf(glass.x+1.025)<.058 or absf(glass.x-.05)<.058:
			continue
		if glass.x< -1.025 and glass.y>1.89:
			continue
		count += 1
	return count>=2

## The shift owns routes and unit availability. Protect active visual clues
## and the natural lightning delay without starting a second event clock.
func approach_clear(state: Dictionary = {}) -> bool:
	if not is_node_ready() or _strike>=.0 or _thunder_delay>.0 or _fixed_witness or _figure.visible:
		return false
	if not state.get("power",_electricity>.5) or state.get("payphone",false):
		return false
	if _reply.ridge.visible or _reply.lot.visible or _yard._alarm.light_energy>.0:
		return false
	var context: Dictionary = state.get("context",state)
	var flags: Dictionary = context.get("flags",{})
	if flags.get("ridge_reply",false) or flags.get("lot_reply",false):
		return false
	if _patrol.body and _patrol.body.visible:
		return false
	return Patrol.patrol_elapsed(context,float(state.get("time",_mission_time)))<.0

func flash_strength() -> float:
	return _flash

func thunder_origin() -> Vector3:
	# The thunder mix is normalized for a 12–16 m spatial proxy. Retain
	# the actual strike's bearing when the player turns during the delay.
	return to_global(_atmosphere.bearing*13.2+Vector3.UP*5.41)

func _in_sight() -> bool:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return false
	var eyes := cam.global_position
	if _patrol.body and _patrol.body.visible:
		return false
	var head := SIGHTING + Vector3.UP * 1.7
	if eyes.z <= -1.7 or not cam.is_position_in_frustum(head):
		return false
	var frame := get_viewport().get_visible_rect()
	var on_screen := cam.unproject_position(head)
	if not frame.grow_individual(-frame.size.x*.077,-frame.size.y*.094,
			-frame.size.x*.077,-frame.size.y*.193).has_point(on_screen):
		return false
	var p := eyes.lerp(head, (-1.7 - eyes.z)/(head.z - eyes.z))
	if p.x < -2.058 or p.x > 1.14 or p.y < .88 or p.y > 2.12:
		return false
	return absf(p.x+1.025)>.054 and absf(p.x-.05)>.054

func _set_flash(intensity: float) -> void:
	var strength := intensity * (.21 if _reduced_flash else 1.)
	_flash = clampf(strength,.0,1.)
	_atmosphere.flash(strength)
	if _haze.visible and not _fixed_witness:
		# A fold in the rain. Ease the outline through the cloud pulse and
		# let the flood reclaim it before the incidental mesh is hidden.
		var presence := smoothstep(.0,.24,_strike)*(1.-smoothstep(.486,1.052,_strike))
		_figure.material_override.set_shader_parameter("presence",presence*.91)
		_haze.material_override.set_shader_parameter("strength",presence*(.117+strength*.163))
	# The silent one stands over the south steps. Little of it reaches the
	# windows, so the hall is lit from the door and not from the desk.
	var windows := strength * (.125 if _sheet else 1.)
	_lightning.light_energy = windows * 2.89
	Room.lightning(windows)
	for mat in _weather_materials:
		mat.set_shader_parameter("flash",strength)

## Start a lightning event. Optional sighting is one-shot per visit.
func strike(reveal := false) -> void:
	# Decide once, before the cloud brightens. Incoming speech clears the
	# dwell clock without cancelling the weather or consuming the visit.
	# A change during the pulse cannot add or abruptly remove a silhouette.
	var show := reveal and _background_clear and _strike<.0 and not _witnessed and not _fixed_witness
	_watched = .0
	_strike = .0
	_lightning.position = _atmosphere.begin(show or _fixed_witness,_reduced_flash)
	_next = _rand(32.,69.) / (.57 + _storm*.74)
	_thunder_delay = _rand(1.8, 4.7)
	if show:
		_show_witness(true)
		_witnessed = true
		_reveal_armed = false
		witnessed.emit()

## A single flash behind the south door, with no thunder to follow. It is
## the only light that can come while the storm itself holds still.
func sheet() -> void:
	if _strike >= .0:
		return
	_strike = .0
	_sheet = true
	_lightning.position = _atmosphere.begin(false,true)

func patrol_passing() -> bool:
	return _patrol.body != null and _patrol.body.visible

## The physical surveillance monitor may see the flooded apron while
## the main eye looks away. Retain the shared meshes on capture frames
## only. This secondary view never drives mirrors, weather or sightings.
func bind_return(view: SubViewport) -> void:
	_return_view = view

func _return_due() -> bool:
	if not is_instance_valid(_return_view) or not _return_view.is_inside_tree():
		return false
	var mode := _return_view.render_target_update_mode
	if mode==SubViewport.UPDATE_ONCE and not RenderingServer.frame_post_draw.is_connected(_finish_return):
		RenderingServer.frame_post_draw.connect(_finish_return,CONNECT_ONE_SHOT)
	return mode in [SubViewport.UPDATE_ONCE,SubViewport.UPDATE_ALWAYS]

func _finish_return() -> void:
	# The Compatibility renderer can leave UPDATE_ONCE cached on the
	# scene node after consuming it. A new monitor capture rearms it.
	if is_instance_valid(_return_view) and _return_view.render_target_update_mode==SubViewport.UPDATE_ONCE:
		_return_view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _hall_blocks_view(cam: Camera3D, p: Vector3) -> bool:
	if p.z<=4. or p.z>=7.60 or absf(p.x)>=.80 or p.y<=.80 or p.y>=2.31:
		return false
	# The rear wire glass is opaque. Both real window banks are through
	# the 1.78 × 2.31 m doorway at z=4. Keep a 15 cm border on every
	# side. A single plane must exclude the entire opening.
	for plane in cam.get_frustum():
		if plane.distance_to(Vector3(.0,1.155,4.))>plane.normal.abs().dot(Vector3(1.04,1.31,.15)):
			return true
	return false

func _frame(cam: Camera3D) -> void:
	# Exterior and peephole cameras must see past the station.
	# Lights stay on the parent so a flash still reaches the wall behind you.
	if not cam:
		_service_truck.visible = true
		_scenery.visible = true
		return
	var p := cam.global_position
	var inside := p.x > -3.61 and p.x < 3.66 and p.z > -1.61 and p.z < 4. and p.y > .0 and p.y < 2.85
	var blocked := not inside and is_instance_valid(_return_view) and _hall_blocks_view(cam,p)
	var show := _return_due() or not (inside or blocked)
	# Standalone exterior tools have no interior walls. When the
	# in-room monitor captures, its lens may see around the jamb.
	var service := show or not is_instance_valid(_return_view) or not _jamb.is_point_over(p)
	if _service_truck.visible!=service:
		_service_truck.visible = service
	for pane in _panes:
		pane.in_frame = not blocked and (inside or (_update_glass and _reflections)) and pane._seen(cam)
		show = show or pane.in_frame
	if _scenery.visible != show:
		_scenery.visible = show

func _refresh_windows(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	_frame(camera)
	if _update_glass or not _reflections:
		var lighting := _reflected_lights+2.*_electricity+(4. if _room_lamp else .0)
		# At most one mirror update per frame, even when facing the corner.
		var first := _next_pane
		var changed := _panes[first].tick(camera,delta,_reflections,lighting,false,_reflection_quality)
		if changed:
			_next_pane = 1-first
		_panes[1-first].tick(camera,delta,_reflections,lighting,changed,_reflection_quality)

func _process(delta: float) -> void:
	_age += delta
	if _panes[0].view:
		_refresh_windows(delta)
	_yard.tick(delta)
	# During a manual carrier test the visible reference is the red marker.
	# Keep it lit above the paired white lamps for the whole observation.
	var fixed := _reduced_flash or _reply.ridge.visible or _reply.lot.visible
	_beacon.set_shader_parameter("strength",1.37 if fixed else .61+smoothstep(.55,.97,cos(_age*2.3)) * 1.16)
	_ease_witness(delta)
	if _quiet:
		if _sheet:
			_brighten(delta)
		elif _strike >= .0:
			_set_flash(0.)
			_strike = -1.
			_show_witness(_fixed_witness)
		_thunder_delay = -1.
		return
	if _thunder_delay > .0:
		_thunder_delay -= delta
		if _thunder_delay <= .0:
			thunder.emit()
	if _window_reserved and _strike<.0:
		return
	_next -= delta
	if _reveal_armed and _strike < .0 and not _fixed_witness:
		if _background_clear and _watching and _in_sight():
			_watched += delta
			if _watched > 1.15:
				strike(true)
		else:
			_watched = .0
	if _next <= .0 and _storm > .18:
		strike()
	if _strike >= .0:
		_brighten(delta)

func _brighten(delta: float) -> void:
	_strike += delta
	# Single broad cloud pulse with one muted secondary return.
	var flash := smoothstep(.0,.099,_strike) * (1. - smoothstep(.11,.82,_strike))
	if not _reduced_flash:
		flash += .31 * maxf(.0, 1.-absf(_strike-.32)*10.)
	_set_flash(flash)
	if _strike > 1.07:
		_show_witness(_fixed_witness)
		_strike = -1.
		_sheet = false
