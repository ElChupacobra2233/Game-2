extends "res://storm/relay/site.gd"
## The camera looks downstream across the pool. The staff bolted to the east
## wing wall has its zero eight metres below this set's construction datum.

const DATUM := 8.
const SPILL := 11.2
const CENTERS := [-3.64,0.,3.64]
var gates: Array[MeshInstance3D] = []
var beacons: Array[MeshInstance3D] = []
var selected := -1
var head := .0
var line: MeshInstance3D
var ballast := ShaderMaterial.new()
var overtopping := false
var surge := -1.

func model() -> void:
	eye = Vector3(1.14,7.28,13.58)
	aim = Vector3(-.792,2.49,-5.41)
	fov = 46.1
	# Buttressed spillway, upstream racks, gantry and safety rails.
	site.box(Vector3(0.,-.35,-7.13),Vector3(11.84,12.31,.68),INK)
	for side in [-1.,1.]:
		_weir(side)
		var wing := Vector3(15.23*side,.3,-6.56)
		site.box(wing,Vector3(13.32,11.72,1.34),SAND)
		site.box(wing+Vector3.UP*5.76,Vector3(13.51,.32,1.473),ZINC)
		for k in range(1,5):
			var p := Vector3((6.63+k*2.78)*side,.0,-5.88)
			site.box(p,Vector3(.43,12.14,.75),SAND)
			site.box(p+Vector3.UP*6.04,Vector3(.48,.214,.83),ZINC)
	for n in range(4):
		var p := Vector3(-5.46+3.64*n,.0,-6.11)
		site.box(p,Vector3(.713,12.44,1.92),SAND)
		site.box(p+Vector3(.0,1.75,.788),Vector3(.448,8.47,.71),SAND)
		site.box(p+Vector3(.0,6.15,.141),Vector3(.851,.352,2.24),ZINC)
		# Guides rise behind the service rail. An open gate stays in its
		# overhead track, held by the pair of drums on the operating deck.
		var gantry := p+Vector3(.0,6.16,.0)
		for side in [-1.,1.]:
			var guide := gantry+Vector3(.251*side,.0,.04)
			site.bar(guide,guide+Vector3.UP*5.54,.167,ZINC,.51)
			site.bar(guide+Vector3.BACK*.26,guide+Vector3(.0,5.54,.26),.198,METAL)
		for i in range(6):
			var q := gantry+Vector3(.0,.895*i,.27)
			site.bar(q-Vector3.RIGHT*.226,q+Vector3(.226,.895,.0),.077,ZINC)
			site.bar(q+Vector3.RIGHT*.226,q+Vector3(-.226,.895,.0),.077,ZINC)
		for s in [-1.,1.]:
			var rail := p+Vector3(.36*s,1.98,.126)
			site.box(rail,Vector3(.139,8.52,.626),METAL)
			site.box(rail+Vector3(.0,.0,.34),Vector3(.172,8.52,.05),ROAD)
	site.box(Vector3(.0,6.17,-5.192),Vector3(11.86,.348,1.01),SAND)
	site.box(Vector3(.0,11.72,-6.),Vector3(12.03,.47,1.09),METAL)
	for i in range(22):
		var p := Vector3(-16.8+1.6*i,6.29,-5.28)
		site.rod(p,p+Vector3.UP*1.08,.036,ROAD)
	for y in [6.91,7.35]:
		site.rod(Vector3(-17.,y,-5.28),Vector3(17.,y,-5.28),.034,ROAD)
	for i in range(3):
		_gate(i,CENTERS[i])
	_staff()
	# West bank transformer shed, conduit, access ladder, and utility cables.
	site.box(Vector3(8.47,7.72,-7.57),Vector3(4.34,3.14,3.31),SAND)
	site.box(Vector3(8.47,9.32,-7.57),Vector3(4.85,.228,3.85),ZINC)
	site.box(Vector3(8.08,7.83,-5.85),Vector3(2.79,1.35,.148),GLASS)
	for i in range(4):
		site.box(Vector3(6.78+.851*i,7.84,-5.74),Vector3(.047,1.35,.066),ZINC)
	sign_id(signs,13,Vector3(8.,8.83,-5.84),Vector2(2.75,.584))
	for side in [-1.,1.]:
		site.rod(Vector3(8.777+side*.29,.0,-5.5),Vector3(8.777+side*.29,7.18,-5.5),.042,ROAD)
		for k in range(3):
			var p := Vector3(10.74*side,10.72,-8.54+k*.26)
			site.cable(p,Vector3(-p.x,9.26,p.z),1.69,.038,INK,20)
	for i in range(25):
		site.bar(Vector3(8.487,.32*i,-5.5),Vector3(9.067,.32*i,-5.5),.042,ZINC)
	var key := Vector3(5.963,6.73,-4.66)
	area_light(key,ORANGE,4.81,14.4)
	area_light(Vector3(-5.47,5.31,-3.39),CYAN,3.733,13.86)
	signal_lamp(key,ORANGE,.132)
	channel_surface(key,ORANGE,true)
	flood.mesh = _pool()
	_log_boom()

func _log_boom() -> void:
	var boom := Batch.new()
	# The chain crosses the intake well in front of the measuring staff.
	for s in [-1.,1.]:
		var guide := Vector3(8.29*s,.0,3.41)
		site.rod(guide-Vector3.UP*3.,guide+Vector3.UP*5.36,.138,METAL,9)
		site.rod(guide+Vector3.UP*4.92,guide+Vector3.UP*5.22,.148,ROAD,9)
		site.rod(guide+Vector3.UP*5.22,guide+Vector3.UP*5.36,.149,WHITE,9)
	for i in range(40):
		var start := Vector3(-8.29+.4145*i,.067,3.41)
		boom.bar(start,start+Vector3.RIGHT*.416,.027,METAL)
	for i in range(9):
		var p := Vector3((i-4)*1.812,.021,3.41)
		boom.rod(p-Vector3.RIGHT*.344,p+Vector3.RIGHT*.344,.193,ROAD,11)
		for s in [-1.,1.]:
			var end: Vector3 = Vector3.RIGHT*s
			boom.rod(p+end*.352,p+end*.457,.18,ROAD,11,.129)
			boom.rod(p+end*.457,p+end*.554,.123,INK,10,.051)
			boom.rod(p+end*.191,p+end*.264,.201,WHITE,11)
			boom.rod(p+end*.316,p+end*.367,.214,INK,11)
	ballast.shader = preload("res://storm/relay/boom.gdshader")
	ballast.set_shader_parameter("weather",WEATHER)
	line = add(boom.mesh(),"Floating log boom",ballast)
	line.extra_cull_margin = 1.57

func _weir(side: float) -> void:
	# Unpowered overflow slots under each end of the motor bridge. These
	# remain independent of the labelled operators and the gate selector.
	var sill := Vector3(7.16*side,SPILL-DATUM,-6.449)
	site.box(sill+Vector3.DOWN*4.5,Vector3(2.862,8.99,1.716),SAND)
	site.box(sill+Vector3(.0,-.085,.027),Vector3(2.871,.17,1.831),METAL)
	site.box(sill+Vector3(.0,-.171,.968),Vector3(2.666,.235,.083),ROAD)
	for i in range(8):
		var stripe := sill+Vector3(-1.171+.334*i,-.171,1.018)
		site.box(stripe,Vector3(.137,.257,.036),INK,Basis(Vector3.BACK,-.49))
	for s in [-1.,1.]:
		site.box(sill+Vector3(1.357*s,-2.31,.067),Vector3(.393,10.62,1.941),SAND)
		site.box(sill+Vector3(1.361*s,1.107,1.021),Vector3(.209,3.078,.13),METAL)
	site.box(sill+Vector3(.0,2.738,.0),Vector3(3.073,.57,1.938),SAND)
	for i in range(8):
		var rack := sill+Vector3(-1.057+.302*i,.0,.692)
		site.bar(rack,rack+Vector3(.0,2.576,-.352),.077,METAL,.144)
	site.box(sill+Vector3(.0,1.367,.532),Vector3(2.489,.132,.173),METAL)
	site.box(sill+Vector3(.0,.923,-1.886),Vector3(2.74,3.14,.166),INK)
	var plate := sill+Vector3(.0,2.725,.997)
	site.box(plate,Vector3(1.752,.516,.09),INK)
	sign_id(signs,11,plate+Vector3.BACK*.053,Vector2(1.727,.486))

func _pool() -> ArrayMesh:
	# Resolve the bends of the current only at the mouths. One flat strip
	# remains along the staff so readback agrees exactly with the controls.
	var xs := PackedFloat32Array([-46.5])
	var zs := PackedFloat32Array([-7.348])
	for i in range(97):
		xs.append(-9.6+.2*i)
	for i in range(33):
		zs.append(-6.4+.16*i)
	xs.append(46.5)
	zs.append(48.5)
	var points := PackedVector3Array()
	var faces := PackedInt32Array()
	for z in zs.size():
		for x in xs.size():
			var n := points.size()
			points.append(Vector3(xs[x],.0,zs[z]))
			if x>0 and z>0:
				var m := n-xs.size()
				faces.append_array(PackedInt32Array([m-1,m,n,n,n-1,m-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = faces
	var pool := ArrayMesh.new()
	pool.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return pool

func _gate(index: int, x: float) -> void:
	var base := Vector3(x,.0,-5.914)
	var shutter := Batch.new()
	shutter.box(Vector3(.0,1.81,.0),Vector3(2.766,6.42,.263),Color("637472"))
	for i in range(13):
		shutter.box(Vector3(0.,-1.14+i*.49,.144),Vector3(2.82,.116,.2),METAL)
		shutter.box(Vector3(0.,-1.083+i*.49,.253),Vector3(2.82,.042,.043),ZINC)
	for s in [-1.,1.]:
		shutter.box(Vector3(1.087*s,1.91,.215),Vector3(.124,6.21,.165),METAL)
	shutter.box(Vector3(0.,5.,.042),Vector3(2.79,.115,.424),ROAD)
	gates.append(add(shutter.mesh(),"Lift gate",wet,base))
	site.box(base+Vector3(.0,5.58,.1),Vector3(2.916,1.058,.4),SAND)
	sign_id(signs,8+index,base+Vector3(.0,5.587,.333),Vector2(2.713,.849))
	# Lift motors and drum hoists on the deck.
	var motor := base+Vector3(0.,6.705,-.37)
	site.box(motor,Vector3(1.14,.693,.923),METAL)
	site.rod(motor-Vector3.RIGHT,motor+Vector3.RIGHT,.213,ZINC,12)
	for s in [-1.,1.]:
		site.rod(motor+Vector3.RIGHT*.86*s,motor+Vector3.RIGHT*1.09*s,.336,METAL,12)
		site.bar(motor+Vector3.RIGHT*s,motor+Vector3(s,5.08,-.89),.087,INK)
	var lens := motor+Vector3(.0,.591,.79)
	site.rod(lens-Vector3.UP*.28,lens-Vector3.UP*.07,.175,INK)
	site.rod(lens-Vector3.UP*.086,lens+Vector3.UP*.146,.128,RED,12)
	beacons.append(signal_lamp(lens+Vector3.UP*.047,ORANGE,.157))

func _staff() -> void:
	# Meter ticks and threshold flags have physical Y positions, so the same
	# measured value drives the panel and the line of water across the staff.
	var mast := Vector3(-6.383,10.-DATUM,-.89)
	site.box(mast,Vector3(1.27,8.08,.334),METAL)
	sign_id(signs,24,mast+Vector3.BACK*.178,Vector2(1.235,8.))
	for y in [10.5,11.2]:
		var p := Vector3(mast.x-1.246,y-DATUM,mast.z)
		site.box(p,Vector3(1.481,.502,.201),METAL)
		sign_id(signs,11 if y>11. else 12,p+Vector3.BACK*.147,Vector2(1.45,.47))

func conditions(state: Dictionary) -> void:
	var panel: Dictionary = state.get("panel",{})
	var meters := clampf(float(panel.get("head",8.4)),7.,12.)
	if head!=meters:
		head = meters
		flood.position.y = head - DATUM
		line.position.y = flood.position.y
		overtopping = head>=SPILL
		var over := lerpf(.62,1.,smoothstep(SPILL,12.,head)) if overtopping else .0
		water.set_shader_parameter("overflow",over)
		ballast.set_shader_parameter("over",over)
	var index := clampi(int(panel.get("gate",0)),0,3)
	var age := maxf(.0,float(state.get("time",.0))-float(panel.get("since",-100.)))
	var kick := 1.-smoothstep(.0,18.,age) if index else .0
	if kick!=surge:
		surge = kick
		water.set_shader_parameter("surge",surge)
		ballast.set_shader_parameter("surge",surge)
	if index != selected:
		selected = index
		for i in range(3):
			var lift := selected == i+1
			gates[i].position.y = 6.45 if lift else .0
			beacons[i].visible = lift
		var mouth: float = CENTERS[selected-1] if selected else -100.
		water.set_shader_parameter("spill_x",mouth)
		ballast.set_shader_parameter("gate",mouth)
