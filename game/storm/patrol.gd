extends RefCounted
## South from the sheriff's office, then east on the Exchange frontage.
## On the truck-side detour Vega explicitly leaves the car behind.

const Batch := preload("res://storm/batch.gd")
const LANE := -20.65
const PAVEMENT := .327
const DEPTH := 3.68
const BODY_SCALE := 2.791
const FRAME_SCALE := BODY_SCALE/DEPTH
const INK := Color("10161e")
const NAVY := Color("253341")
const IVORY := Color("ded8be")
const GLASS := Color("19243240")
const GLINT := Color("33485740")
const SILVER := Color("a5b1b4")
const CHROME := Color("dae4db")
const GOLD := Color("ddab44")
const RED := Color("de2812")
const BLUE := Color("1546c9")
const HEADLIGHT := Color("ffe7bc")

var body: MeshInstance3D
var lamps: MeshInstance3D
var last := Vector4.ZERO

const RingBack := preload("res://sim/ring_back.gd")
## From Vega's order to the frontage, and what Tess takes to say it.
const DRIVE := 32.
const HER_CALL := 10.

## When the car sets out along the frontage, or never. However late somebody
## answers, it drives neither through Tess's bell nor through her call.
static func patrol_due(context: Dictionary) -> float:
	if context.get("relay_unit","")!="police" or context.get("approach","")!="orchard":
		return INF
	var orders: Array = context.get("choices",[])
	for i in range(orders.size()-1,-1,-1):
		if orders[i].get("id")=="relay_police":
			var bell := float(context.get("rings",{}).get("relay",-1.))
			var over := bell+RingBack.RING if bell>=0. else -bell
			var due := maxf(float(orders[i].time)+DRIVE,over+HER_CALL)
			return due if due<float(context.get("relay_eta",INF)) else INF
	return INF

static func patrol_elapsed(context: Dictionary, now: float) -> float:
	if now>=float(context.get("relay_eta",INF)):
		return -1.
	var age := now-patrol_due(context)
	return age if age>=.0 and age<=20. else -1.

static func patrol_position(elapsed: float) -> Vector3:
	return Vector3((elapsed-10.)*3.4,PAVEMENT,LANE) if elapsed>=.0 else Vector3.ZERO

static func road(park: Batch) -> void:
	# The local access road stands above the drainage ditch. Its markings
	# and edging share the existing county works draw and flood reflection.
	var old := park.local
	park.local = _extension()
	park.box(Vector3(.0,PAVEMENT-.504,-21.97),Vector3(83.,1.008,6.223),NAVY)
	park.box(Vector3(.0,PAVEMENT+.003,-19.14),Vector3(82.,.008,.081),IVORY)
	for i in range(19):
		park.box(Vector3(i*4.18-37.62,PAVEMENT+.003,-21.94),Vector3(2.05,.008,.079),GOLD)

	park.local = old

static func _extension() -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*DEPTH),Vector3.DOWN*PAVEMENT*(DEPTH-1.))

static func clear_lane(p: Vector3) -> Vector3:
	if p.z< -18.32 and p.z> -25.82:
		p.z = -25.82+(p.z+18.32)*.41
	return p

func sync(world, state: Dictionary, now: float, reduced: bool) -> void:
	var elapsed := patrol_elapsed(state.get("context",{}),now)
	var origin := patrol_position(elapsed)
	# Sound uses the same clock and transform, including on loading mid-pass.
	state.patrol_elapsed = elapsed
	state.patrol_position = origin
	if elapsed<.0:
		if body and body.visible:
			body.visible = false
			lamps.visible = false
			last = Vector4.ZERO
			world._water.set_shader_parameter("cruiser",last)
		return
	if not body:
		_build(world)
	body.visible = true
	lamps.visible = true
	body.position = origin
	lamps.position = origin
	var phase := .0 if reduced else .415*cos(elapsed*TAU*.804)
	var falloff := 1.-smoothstep(25.,34.,absf(origin.x))
	last = Vector4(origin.x*DEPTH,origin.z*DEPTH,(.625+phase)*falloff,(.625-phase)*falloff)
	world._water.set_shader_parameter("cruiser",last)
	body.material_override.set_shader_parameter("rotor",Vector2(last.z,last.w))
	lamps.material_override.set_shader_parameter("rotor",Vector3(last.z,last.w,falloff))

func _build(world) -> void:
	var b := Batch.new()
	_chassis(b)
	_cabin(b)
	_trim(b)
	var coating: ShaderMaterial = world._weather("cruiser",true)
	body = world._add(b.mesh(),"Vega · county patrol",coating)
	var glows := Batch.new()
	_halo(glows,Vector3(-.457,1.586,.932),Vector2(3.496,3.127),RED,.1)
	_halo(glows,Vector3(-.135,1.586,.932),Vector2(3.496,3.127),BLUE,.3)
	_halo(glows,Vector3(-2.515,.801,.944),Vector2(1.891,1.486),RED,.5)
	_halo(glows,Vector3(2.497,.666,.934),Vector2(2.318,1.672),HEADLIGHT,.7)
	_halo(glows,Vector3(6.005,.51,.874),Vector2(7.24,1.054),HEADLIGHT,.9)
	for x in [-1.478,1.423]:
		_halo(glows,Vector3(x-1.034,.209,1.022),Vector2(1.784,.411),Color("94b7c8"),1.)
	var scattering := ShaderMaterial.new()
	scattering.shader = preload("res://storm/patrol.gdshader")
	scattering.set_shader_parameter("weather",world.WEATHER)
	scattering.render_priority = -2
	lamps = world._add(glows.mesh(),"Through the rain",scattering)
	var carriage := Node3D.new()
	carriage.name = "Exchange frontage"
	world._scenery.add_child(carriage)
	carriage.transform = _extension()
	# Keep the moving and parked units at the same physical scale and
	# preserve the elapsed-time origin used for positional audio.
	body.scale = Vector3.ONE*FRAME_SCALE
	lamps.scale = body.scale
	world._water.set_shader_parameter("cruiser_scale",BODY_SCALE)
	world._water.set_shader_parameter("road_height",PAVEMENT)
	body.reparent(carriage,false)
	lamps.reparent(carriage,false)

func _halo(b: Batch, pos: Vector3, size: Vector2, color: Color, code: float) -> void:
	var x := Vector3.RIGHT*size.x*.5
	var y := Vector3.UP*size.y*.5
	color.a = code
	b.quad(pos-x+y,pos+x+y,pos+x-y,pos-x-y,color)

func _chassis(b: Batch) -> void:
	# A five-metre body-on-frame sedan. Rolled shoulders taper from a high
	# deck to a lower hood. Open wheel wells interrupt the lower sill line.
	var rows: Array = []
	for section in [[-2.631,.831,.828],[-2.477,.902,.951],[-1.693,.973,.989],
			[-1.076,.986,.984],[1.064,.983,.929],[1.814,.96,.872],
			[2.481,.887,.739],[2.576,.769,.712]]:
		var x: float = section[0]
		var w: float = section[1]
		var y: float = section[2]
		var points := [Vector3(x,y,-w*.83),Vector3(x,y+.022,.0),Vector3(x,y,w*.83),
				Vector3(x,y-.061,w),Vector3(x,.723,w),Vector3(x,.723,-w),Vector3(x,y-.061,-w)]
		if not rows.is_empty():
			var prev: Array = rows.back()
			for i in points.size():
				var n := (i+1)%points.size()
				b.quad(prev[i],points[i],points[n],prev[n],NAVY)
		rows.append(points)
	b.box(Vector3(.0,.527,.0),Vector3(4.783,.448,1.568),INK)
	b.box(Vector3(-.055,.034,.0),Vector3(4.815,.048,1.448),INK)
	b.box(Vector3(-.055,.55,.0),Vector3(2.125,.424,1.927),NAVY)
	for side in [-1.,1.]:
		var f: float = side
		b.box(Vector3(2.202*f,.549,.0),Vector3(.642,.393,1.739),NAVY)
		b.box(Vector3(2.485*f,.461,.0),Vector3(.233,.189,1.818),INK)
		b.box(Vector3(2.491*f,.526,.0),Vector3(.259,.046,1.855),SILVER)
		for axle in [-1.478,1.423]:
			var p := Vector3(axle,.342,.952*f)
			var outward := Vector3.BACK*f
			b.rod(p-outward*.264,p,.342,INK,18)
			b.rod(p,p+outward*.025,.227,SILVER,15,.205)
			b.rod(p+outward*.026,p+outward*.032,.149,NAVY,12)
			b.rod(p+outward*.032,p+outward*.061,.088,CHROME,10)
			if f>.0:
				# Vertex alpha .45 rotates this wheel detail in the paint pass.
				for k in 8:
					var angle := k*TAU/8.
					var ring := Vector3(cos(angle),sin(angle),.0)
					b.bar(p+ring*.081+outward*.041,p+ring*.171+outward*.041,
							.038,Color("a6acb173"),.012)
					b.bar(p+ring*.269+outward*.004,p+ring*.293+outward*.004,
							.012,Color("56575673"),.006)
			var start := p+Vector3.RIGHT*.392
			for j in range(1,12):
				var t := j*PI/11.
				var end := p+Vector3(cos(t),sin(t),.0)*.392
				b.bar(start-outward*.063,end-outward*.063,.069,NAVY,.164)
				b.bar(start+outward*.017,end+outward*.017,.026,SILVER)
				start = end

func _cabin(b: Batch) -> void:
	var front := Vector3(.311,1.394,.0)
	var tail := Vector3(-.922,1.401,.0)
	var windshield := Vector3(1.159,.893,.0)
	var back := Vector3(-1.589,.97,.0)
	var narrow := Vector3.BACK*.714
	var wide := Vector3.BACK*.899
	b.quad(front-narrow,front+narrow,windshield+wide,windshield-wide,GLINT)
	b.quad(tail+narrow,tail-narrow,back-wide,back+wide,GLASS)
	b.quad(tail-narrow,tail+narrow,front+narrow,front-narrow,NAVY)
	b.box(Vector3(-.304,1.429,.0),Vector3(1.17,.063,1.314),NAVY)
	for side in [-1.,1.]:
		var a: Vector3 = tail+narrow*side
		var d: Vector3 = front+narrow*side
		var c: Vector3 = windshield+wide*side
		var e: Vector3 = back+wide*side
		b.quad(a,d,c,e,GLASS)
		b.bar(a,d,.083,SILVER)
		b.bar(a.lerp(d,.31),e.lerp(c,.231),.044,NAVY)
		b.bar(d,c,.067,SILVER)
		b.bar(e,a,.155,NAVY)
		b.bar(a.lerp(d,.548),e.lerp(c,.485),.111,INK)
		b.bar(a.lerp(d,.58),e.lerp(c,.509),.029,SILVER)
		b.bar(e,c,.047,SILVER)
		var mirror := Vector3(.755,1.011,1.01*side)
		b.box(mirror,Vector3(.158,.101,.217),INK)
		b.box(mirror+Vector3.RIGHT*.036,Vector3(.112,.071,.24),SILVER)
		b.bar(Vector3(-.297,1.439,.588*side),Vector3(-.297,1.537,.588*side),.059,INK)
	b.box(Vector3(-.296,1.521,.0),Vector3(.616,.059,1.589),INK)
	b.box(Vector3(-.457,1.599,.0),Vector3(.286,.142,1.557),RED)
	b.box(Vector3(-.135,1.599,.0),Vector3(.286,.142,1.557),BLUE)
	b.rod(Vector3(-1.942,.91,.485),Vector3(-2.025,1.968,.485),.014,INK,5,.006)

func _trim(b: Batch) -> void:
	b.box(Vector3(2.511,.651,.0),Vector3(.113,.148,1.634),INK)
	b.box(Vector3(-2.548,.713,.0),Vector3(.156,.249,1.568),NAVY)
	for side in [-1.,1.]:
		b.box(Vector3(2.535,.673,.688*side),Vector3(.126,.156,.494),HEADLIGHT)
		b.box(Vector3(2.431,.656,.907*side),Vector3(.184,.109,.093),GOLD)
		b.box(Vector3(-2.539,.742,.693*side),Vector3(.19,.149,.46),RED)
		b.box(Vector3(-.014,.652,.976*side),Vector3(2.115,.532,.028),IVORY)
		b.box(Vector3(-.014,.537,.995*side),Vector3(2.076,.079,.019),GOLD)
		b.box(Vector3(-.014,.471,.995*side),Vector3(2.076,.023,.019),NAVY)
		b.box(Vector3(-.014,.853,.995*side),Vector3(2.076,.021,.019),NAVY)
		b.box(Vector3(-1.768,.824,.982*side),Vector3(1.382,.029,.021),GOLD)
		b.box(Vector3(1.526,.804,.973*side),Vector3(.962,.029,.027),GOLD)
		b.rod(Vector3(-1.975,.674,.926*side),Vector3(-1.975,.674,.966*side),.081,NAVY,10)
		b.box(Vector3(-.143,.651,1.005*side),Vector3(.017,.51,.013),INK)
		for x in [-.914,-.012]:
			b.box(Vector3(x,.831,1.006*side),Vector3(.162,.047,.036),INK)
		var p := Vector3(.434,.669,1.013*side)
		for i in 6:
			var d := Vector3(cos(i*TAU/6.),sin(i*TAU/6.),.0)
			var n := Vector3(d.y,-d.x,.0)
			b.quad(p,p+d*.103+n*.092,p+d*.201,p+d*.103-n*.092,NAVY)
		b.rod(p,p+Vector3.BACK*.019*side,.093,GOLD,9)
