extends RefCounted
## Service entrance, backup power equipment and the highway call box.

const Batch = preload("res://storm/batch.gd")
const BOARD := Color("#797461")
const ASPHALT := -.61
const RUBBER := Color("#16191b")
const IRON := Color("#393e3d")
const ZINC := Color("#8e9389")
const BRASS := Color("#ad8051")
const ROAD := Color("#e9ad46")
const KHAKI := Color("#7c806e")
const RED := Color("#923d26")
const GLASS := Color("#526c75")
const FUEL := Color("#c0b99f")
const BLUE := Color("#1e5674")
const ATLAS := preload("res://storm/yard.png")
const PLATE := {
	"hood": Rect2(.002,.002,.496,.121),
	"number": Rect2(.002,.127,.496,.214),
	"tel": Rect2(.002,.346,.496,.152),
	"start": Rect2(.502,.002,.496,.371),
	"diesel": Rect2(.502,.377,.496,.121),
	"posted": Rect2(.002,.502,.496,.371),
	"clear": Rect2(.002,.877,.496,.121),
	"station": Rect2(.502,.502,.496,.246),
	"gate": Rect2(.502,.752,.496,.246),
}

var _world
var _surface: Material
var _signs := StandardMaterial3D.new()
var _yard := Batch.new()
var _mirror := Batch.new()
var _plates := Batch.new()
var _weave := Batch.new()

func build(world) -> void:
	_world = world
	_surface = world._weather("service",true)
	_signs.albedo_texture = ATLAS
	_signs.roughness = .46
	_signs.cull_mode = BaseMaterial3D.CULL_DISABLED
	_signs.emission_enabled = true
	_signs.emission_texture = ATLAS
	_signs.emission = Color.WHITE
	_signs.emission_energy_multiplier = .035
	_stoop()
	_gate()
	_diesel()
	_power_house()
	_telegraph()
	_payphone()
	world._add(_yard.mesh(),"South entrance",_surface)
	world._add(_plates.mesh(),"Posted notices",_signs)
	var fence := ShaderMaterial.new()
	fence.shader = preload("res://storm/fence.gdshader")
	world._add(_weave.mesh(),"Storm gate",fence)
	world._mirror(_mirror.mesh())
	_yard = null
	_mirror = null
	_plates = null
	_weave = null

func _sign(batch: Batch, label: String, center: Vector3, size: Vector2, yaw: float) -> void:
	var x := Basis(Vector3.UP,yaw).x * size.x * .5
	var y := Vector3.UP * size.y * .5
	var rect: Rect2 = PLATE[label]
	batch.quad(center-x+y,center+x+y,center+x-y,center-x-y,
			Color.WHITE,rect.position.x,rect.end.x,rect.position.y,rect.end.y)

func _stoop() -> void:
	# Rubber threshold and the three yellow nosings disappear in that order as the lot fills.
	_yard.box(Vector3(0.,-.161,9.13),Vector3(2.37,.23,2.08),BOARD)
	_yard.box(Vector3(0.,-.045,8.30),Vector3(1.05,.027,.39),RUBBER)
	for i in range(3):
		var p := Vector3(0.,-.13-i*.18,10.08+i*.316)
		_yard.box(p,Vector3(2.255,.166,.325),BOARD)
		_yard.box(p+Vector3(0.,.061,.15),Vector3(2.265,.055,.072),ROAD)
		for k in range(3):
			_yard.box(p+Vector3(0.,.084,.091-k*.025),Vector3(2.05,.005,.009),IRON)
	_mirror.box(Vector3(0.,-.4,9.18),Vector3(2.37,.74,2.32),BOARD)
	# A shallow sheet-metal awning and square posts anchored through the landing.
	_yard.box(Vector3(0.,2.79,9.273),Vector3(3.08,.113,2.28),IRON)
	_yard.box(Vector3(0.,2.725,10.41),Vector3(3.14,.184,.069),ZINC)
	for j in range(23):
		_yard.box(Vector3(-1.43+j*.13,2.717,9.272),Vector3(.044,.05,2.259),ZINC)
	for s in [-1.,1.]:
		var leg := Vector3(s*1.092,0.,10.035)
		_yard.box(leg+Vector3.UP*1.32,Vector3(.099,2.742,.099),ZINC)
		_yard.box(leg+Vector3.UP*.031,Vector3(.152,.14,.152),IRON)
		_yard.bar(leg+Vector3.UP*2.23,leg+Vector3(-s*.46,2.686,0.),.053,IRON)
		var floor_ := Vector3(s*1.036,ASPHALT,11.025)
		_yard.rod(floor_,floor_+Vector3.UP*.998,.036,ROAD,10)
		_yard.rod(floor_+Vector3.UP*.998,leg+Vector3.UP*.965,.036,ROAD,10)
		_yard.rod(floor_+Vector3.UP*.513,leg+Vector3.UP*.48,.023,ROAD,10)
		for h in [.475,.965]:
			_yard.rod(leg+Vector3.UP*h,leg+Vector3(0.,h,-1.974),.036,ROAD,10)
		_yard.rod(leg+Vector3(0.,-.12,-.91), leg+Vector3(0.,.972,-.91),.037,ROAD)
	# The near light sits high enough to stay outside the door's peephole.
	var light_pos := Vector3(0.,2.617,9.859)
	_yard.box(light_pos+Vector3.UP*.023,Vector3(.583,.094,.218),IRON)
	var shade := BoxMesh.new()
	shade.size = Vector3(.486,.053,.148)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#ffc77c")
	_world._bulbs.append(_world._add(shade,"Porch lens",glow,light_pos-Vector3.UP*.036))
	var down: OmniLight3D = _world._light("Under the canopy",light_pos-Vector3.UP*.157,Color("#ffbd76"),1.59,5.4)
	down.light_cull_mask = 2
	_world._lamps.append(down)
	var battery: OmniLight3D = _world._light("Egress battery",Vector3(-1.05,1.9,9.71),Color("#db5735"),.306,3.5)
	battery.light_cull_mask = 2

func _gate() -> void:
	# County maintenance gate with one dropped leaf. Two offset faces avoid coplanar links.
	var positions := [-13.,-10.4,-7.8,-5.2,-2.66,-1.584,1.584,4.16,6.8,9.4,12.]
	for i in range(positions.size()):
		var x: float = positions[i]
		var base := Vector3(x,ASPHALT,15.06)
		var radius := .073 if i in [5,6] else .041
		_yard.rod(base,base+Vector3.UP*2.718,radius,ZINC,10)
		_yard.rod(base+Vector3.UP*2.713,base+Vector3.UP*2.76,radius*1.22,IRON,10)
		_mirror.bar(base,base+Vector3.UP*2.75,radius*1.94,IRON)
		if i == 0 or i == 6:
			continue
		var a := Vector3(positions[i-1],1.828,15.06)
		var b := Vector3(x,1.828,15.06)
		_yard.rod(a,b,.033,ZINC)
		_weave.quad(a,b,b-Vector3.UP*2.38,a-Vector3.UP*2.38,Color.WHITE)
		for k in [2.026,2.158]:
			var p := Vector3(a.x,k,15.06)
			_yard.bar(p, Vector3(b.x,k,15.06),.008,IRON)
	for s in [-1.,1.]:
		var top := Vector3(s*1.469,1.636,15.043)
		var latch := Vector3(s*.062,1.60 if s>0. else 1.646,14.91)
		var drop := Vector3.DOWN*1.953
		_yard.rod(top,latch,.033,ZINC)
		_yard.rod(top+drop,latch+drop,.033,ZINC)
		_yard.rod(top,top+drop,.034,ZINC)
		_yard.rod(latch,latch+drop,.034,ZINC)
		_yard.bar(top+drop,latch,.033,ZINC)
		for h in [1.424,.134]:
			_yard.box(Vector3(s*1.52,h,15.046),Vector3(.168,.105,.146),IRON)
		_weave.quad(top,latch,latch+drop,top+drop,Color.WHITE)
		_mirror.bar(latch,latch+drop,.064,IRON)
		_mirror.bar(top,latch,.059,IRON)
	for i in range(4):
		var y := .88+i*.042
		_yard.cable(Vector3(-.126,y,14.87),Vector3(.146,y-.061,14.89),.095,.023,IRON,6)
	_yard.box(Vector3(.057,.712,14.842),Vector3(.127,.154,.075),BRASS)
	_yard.rod(Vector3(.057,.71,14.794),Vector3(.057,.71,14.844),.018,RUBBER)
	_yard.box(Vector3(.824,1.268,14.908),Vector3(.797,.561,.065),ZINC)
	_sign(_plates,"posted",Vector3(.824,1.268,14.871),Vector2(.784,.552),PI)
	_sign(_plates,"gate",Vector3(-.928,.686,14.926),Vector2(.666,.333),PI)

func _diesel() -> void:
	var center := Vector3(3.419,.697,13.11)
	_yard.rod(center-Vector3.RIGHT*1.44, center+Vector3.RIGHT*1.44,.697,FUEL,24)
	_mirror.bar(center-Vector3.RIGHT*1.45, center+Vector3.RIGHT*1.45,1.35,FUEL)
	for s in [-1.,1.]:
		var p: Vector3 = center + Vector3.RIGHT * 1.43*s
		_yard.rod(p,p+Vector3.RIGHT*.19*s,.698,FUEL,24,.605)
		_yard.rod(p+Vector3.RIGHT*.19*s,p+Vector3.RIGHT*.26*s,.603,FUEL,24,.324)
		var band: Vector3 = center+Vector3.RIGHT*.923*s
		_yard.rod(band,band+Vector3.RIGHT*.105,.718,IRON,24)
		_yard.box(band+Vector3(.054,-.827,0.),Vector3(.17,.875,1.14),IRON)
		for z in [-.83,.83]:
			var bollard := center + Vector3(s*1.696,0.,z)
			bollard.y = ASPHALT
			_yard.rod(bollard,bollard+Vector3.UP*1.58,.098,ROAD,12)
			_yard.rod(bollard+Vector3.UP*1.29,bollard+Vector3.UP*1.466,.101,RUBBER,12)
			_mirror.bar(bollard,bollard+Vector3.UP*1.58,.177,ROAD)
	var filler := center + Vector3(.666,.655,0.)
	_yard.rod(filler,filler+Vector3.UP*.35,.062,IRON)
	_yard.rod(filler+Vector3.UP*.31,filler+Vector3.UP*.386,.088,RED,12)
	_yard.rod(filler+Vector3(-.92,0.,0.),filler+Vector3(-.92,.57,0.),.045,ZINC)
	_yard.rod(filler+Vector3(-.92,.569,0.),filler+Vector3(-.92,.606,0.),.128,IRON,12,.04)
	_sign(_plates,"diesel",center-Vector3.BACK*.706,Vector2(1.085,.271),PI)

func _power_house() -> void:
	var shed := Vector3(-4.31,1.121,13.09)
	_yard.box(shed,Vector3(3.397,3.426,3.621),IRON)
	_mirror.box(shed,Vector3(3.397,3.426,3.621),IRON)
	var front := shed-Vector3.BACK*1.835
	for i in range(29):
		_yard.box(front+Vector3(-1.657+i*.118,0.,0.),Vector3(.071,3.41,.039),KHAKI)
	_yard.box(shed+Vector3.UP*1.743,Vector3(3.93,.144,4.06),ZINC)
	_yard.box(shed+Vector3.UP*1.65,Vector3(3.89,.117,4.01),IRON)
	var door := front+Vector3(.646,-.236,-.049)
	_yard.box(door,Vector3(1.112,2.308,.071),RUBBER)
	_yard.box(door-Vector3.BACK*.023,Vector3(1.026,2.237,.071),KHAKI)
	_yard.box(door+Vector3(.34,-.12,-.091),Vector3(.142,.063,.106),ZINC)
	_sign(_plates,"start",door+Vector3(0.,.392,-.064),Vector2(.516,.387),PI)
	_sign(_plates,"station",front+Vector3(-.863,.936,-.029),Vector2(1.148,.574),PI)
	for i in range(14):
		_yard.box(front+Vector3(-.834,-.674+i*.078,-.036),Vector3(.928,.059,.076),RUBBER)
	# Transfer cabinet visible from the service door.
	var box := Vector3(-2.43,.921,12.55)
	_yard.box(box,Vector3(.48,1.489,1.088),ZINC)
	_yard.box(box+Vector3(.239,.0,0.),Vector3(.056,1.433,1.026),KHAKI)
	for k in range(3):
		_yard.rod(box+Vector3(.17,.0,.18*k),box+Vector3(.17,-1.58,.18*k),.055,IRON,10)
	for i in range(7):
		_yard.box(box+Vector3(.273,-.531+i*.042,.0),Vector3(.033,.022,.776),IRON)
	_sign(_plates,"clear",box+Vector3(.269,.37,.0),Vector2(.761,.19),PI*.5)

func _telegraph() -> void:
	var poles: Array[Vector3] = []
	for x in [-7.7,-1.86,6.71]:
		var foot := Vector3(x,ASPHALT,17.84)
		var top := foot+Vector3.UP*6.52
		_yard.rod(foot,top,.163,BOARD,10,.089)
		_mirror.bar(foot,top,.264,BOARD)
		_yard.box(top-Vector3.UP*.424,Vector3(1.893,.127,.12),BOARD)
		for dx in [-.834,-.48,.48,.834]:
			_yard.rod(top+Vector3(dx,-.4,0.),top+Vector3(dx,-.159,0.),.042,ZINC)
			_yard.rod(top+Vector3(dx,-.27,0.),top+Vector3(dx,-.213,0.),.083,IRON)
			if not poles.is_empty():
				_yard.cable(poles.back()+Vector3(dx,-.166,0.),top+Vector3(dx,-.166,0.),.48,.021,RUBBER)
		if not poles.is_empty():
			_yard.cable(poles.back()-Vector3.UP*1.305,top-Vector3.UP*1.305,.83,.033,RUBBER)
		poles.append(top)
	_world._lamp(_yard,Vector3(-.79,3.697,16.408),Color("#fac081"),2.49)

const BOX_ORIGIN := Vector3(-8.15,0.,1.22)
const BOX_COLOR := Color("#89d9ef")
const BOX_LAMP := Color("#ffad42")
var _lamp_halo: ShaderMaterial
var _alarm: OmniLight3D
var _amber: StandardMaterial3D
var _ringing := false
var _steady := false
var _cycle := .0
var _intensity := -1.

func _payphone() -> void:
	# Built facing local +Z so the letters read right-handed from the west sill.
	var frame := Transform3D(Basis(Vector3.UP,PI*.5),BOX_ORIGIN)
	var shell := Batch.new()
	var signs := Batch.new()
	var underside := Batch.new()
	for b: Batch in [shell,signs,underside]:
		b.local = frame
	shell.box(Vector3(0.,-.414,0.),Vector3(.866,.406,.711),BOARD)
	shell.box(Vector3(0.,.225,0.),Vector3(.273,.896,.239),IRON)
	shell.box(Vector3(0.,.037,0.),Vector3(.313,.546,.329),ZINC)
	shell.box(Vector3(0.,.367,.0),Vector3(.541,.101,.514),IRON)
	underside.box(Vector3(0.,.08,.0),Vector3(.319,1.,.327),IRON)
	underside.box(Vector3(0.,.901,.0),Vector3(.671,1.126,.48),BLUE)
	# Cast aluminum back, two folded steel cheeks, drip edge and deep blue enamel hood.
	shell.box(Vector3(0.,.886,-.165),Vector3(.678,1.066,.095),BLUE)
	shell.box(Vector3(0.,.886,-.111),Vector3(.589,1.001,.042),ZINC)
	shell.box(Vector3(0.,1.463,.063),Vector3(.786,.056,.617),BLUE)
	shell.box(Vector3(0.,1.329,.331),Vector3(.761,.251,.067),BLUE)
	shell.box(Vector3(0.,.411,.019),Vector3(.721,.053,.507),BLUE)
	shell.box(Vector3(.0,1.243,.254),Vector3(.616,.039,.157),ZINC)
	_sign(signs,"hood",Vector3(0.,1.333,.368),Vector2(.735,.183),.0)
	for side in [-1.,1.]:
		var sx: float = side*.326
		shell.box(Vector3(sx,.91,-.052),Vector3(.063,1.057,.315),BLUE)
		shell.box(Vector3(sx,.819,.127),Vector3(.052,.804,.233),BLUE)
		shell.box(Vector3(sx,1.305,.189),Vector3(.06,.29,.332),BLUE)
		shell.bar(Vector3(sx,1.105,.214),Vector3(sx,1.259,.331),.067,BLUE)
		shell.box(Vector3(sx,.807,.238),Vector3(.043,.736,.023),ZINC)
		shell.box(Vector3(sx*.905,.807,.084),Vector3(.027,.797,.259),GLASS)
		# Tall crash posts can be seen in the changing water.
		var x: float = side*.786
		shell.rod(Vector3(x,ASPHALT,.06),Vector3(x,.406,.06),.073,ROAD,12)
		shell.rod(Vector3(x,.267,.06),Vector3(x,.347,.06),.075,RUBBER,12)
		underside.bar(Vector3(x,ASPHALT,.06),Vector3(x,.406,.06),.152,ROAD)
	# Reflective number plate. This is an inspectable clue from the west window.
	shell.box(Vector3(0.,.34,.266),Vector3(.674,.302,.044),IRON)
	_sign(signs,"number",Vector3(0.,.34,.291),Vector2(.631,.276),.0)
	# Chrome coin unit, coin slot, rotary return, twelve plunger buttons.
	shell.box(Vector3(0.,.848,.005),Vector3(.386,.608,.165),IRON)
	shell.box(Vector3(0.,.842,.104),Vector3(.369,.57,.064),ZINC)
	shell.box(Vector3(0.,.604,.14),Vector3(.34,.085,.039),IRON)
	shell.box(Vector3(.06,.616,.164),Vector3(.138,.029,.011),RUBBER)
	shell.box(Vector3(.048,1.036,.149),Vector3(.177,.043,.028),RUBBER)
	shell.box(Vector3(.056,1.04,.166),Vector3(.102,.012,.014),ZINC)
	_sign(signs,"tel",Vector3(.044,.963,.14),Vector2(.229,.071),.0)
	shell.box(Vector3(.051,.808,.144),Vector3(.137,.177,.015),IRON)
	for i in range(4):
		for j in range(3):
			shell.box(Vector3(.015+.037*j,.865-i*.037,.153),Vector3(.028,.027,.021),FUEL)
	# Handset and steel-armored flex cord.
	for y in [.787,1.061]:
		var p := Vector3(-.129,y,.155)
		shell.rod(p,p+Vector3.BACK*.086,.053,RUBBER,12,.044)
		shell.box(p+Vector3.RIGHT*.009,Vector3(.11,.05,.055),IRON)
	shell.rod(Vector3(-.129,.75,.219),Vector3(-.129,1.075,.219),.024,RUBBER)
	shell.cable(Vector3(-.13,.769,.203),Vector3(-.221,.598,.085),.16,.012,IRON,16)
	# High-visibility call lamp with a black seal and ribbed lens.
	shell.rod(Vector3(0.,1.49,.012),Vector3(0.,1.542,.012),.104,RUBBER,14)
	shell.rod(Vector3(0.,1.65,.012),Vector3(0.,1.671,.012),.083,IRON,14)
	_world._add(shell.mesh(),"Valley public telephone",_surface)
	_world._mirror(underside.mesh())
	var lettering: StandardMaterial3D = _signs.duplicate()
	lettering.emission_enabled = false
	lettering.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lettering.albedo_color = Color("#d5dfde")
	_world._add(signs.mesh(),"Line 0188",lettering)
	var globe := CylinderMesh.new()
	globe.radial_segments = 18
	globe.rings = 1
	globe.top_radius = .081
	globe.bottom_radius = .094
	globe.height = .123
	_amber = StandardMaterial3D.new()
	_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_world._add(globe,"Line lamp",_amber,frame*Vector3(0.,1.592,.012))
	var inside: OmniLight3D = _world._light("Call box canopy",frame*Vector3(0.,1.13,.329),BOX_COLOR,.435,1.413)
	inside.light_cull_mask = 2
	_alarm = _world._light("Call box ringer",frame*Vector3(0.,1.655,.267),BOX_LAMP,.0,3.8)
	_alarm.light_cull_mask = 2
	_lamp_halo = _world._glow(frame*Vector3(0.,1.593,.125),BOX_LAMP,2.15)
	_ring_glow(0.)

func _ring_glow(value: float) -> void:
	if absf(_intensity-value) < .002:
		return
	_intensity = value
	_alarm.light_energy = value * 2.7
	_lamp_halo.set_shader_parameter("strength",value * 1.65)
	_amber.albedo_color = Color("#703616").lerp(Color("#ffd26b"),value)
	_world._water.set_shader_parameter("payphone",value)

func payphone(ringing: bool, reduced_flashes: bool) -> void:
	if _ringing == ringing and _steady == reduced_flashes:
		return
	_ringing = ringing
	_steady = reduced_flashes
	_cycle = 0.
	_ring_glow(1. if _ringing else 0.)

func tick(delta: float) -> void:
	if not _ringing or _steady:
		return
	_cycle += delta
	_ring_glow(.57+.43*cos(_cycle*3.26))
