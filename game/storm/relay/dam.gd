extends "res://storm/relay/site.gd"
## The camera looks downstream across the pool. The staff bolted to the east
## wing wall has its zero eight metres below this set's construction datum.

const DATUM := 8.
const CENTERS := [-3.64,0.,3.64]
var gates: Array[MeshInstance3D] = []
var beacons: Array[MeshInstance3D] = []
var selected := -1
var head := .0

func model() -> void:
	eye = Vector3(1.14,7.28,13.58)
	aim = Vector3(-.81,2.38,-5.41)
	fov = 43.8
	# Buttressed spillway, upstream racks, gantry and safety rails.
	site.box(Vector3(0.,-.35,-7.13),Vector3(34.,12.31,.68),INK)
	for side in [-1.,1.]:
		var wing := Vector3(13.89*side,.3,-6.56)
		site.box(wing,Vector3(16.03,11.72,1.34),SAND)
		site.box(wing+Vector3.UP*5.76,Vector3(16.22,.32,1.473),ZINC)
		for k in range(5):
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
		site.rod(Vector3(7.08+side*.29,.0,-5.5),Vector3(7.08+side*.29,7.18,-5.5),.042,ROAD)
		for k in range(3):
			var p := Vector3(10.74*side,10.72,-8.54+k*.26)
			site.cable(p,Vector3(-p.x,9.26,p.z),1.69,.038,INK,20)
	for i in range(25):
		site.bar(Vector3(6.79,.32*i,-5.5),Vector3(7.37,.32*i,-5.5),.042,ZINC)
	var key := Vector3(5.963,6.73,-4.66)
	area_light(key,ORANGE,4.81,14.4)
	area_light(Vector3(-5.47,5.31,-3.39),CYAN,3.733,13.86)
	signal_lamp(key,ORANGE,.132)
	channel_surface(key,ORANGE,true)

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
	var mast := Vector3(-4.92,10.-DATUM,-.89)
	site.box(mast,Vector3(1.27,8.08,.334),METAL)
	sign_id(signs,24,mast+Vector3.BACK*.178,Vector2(1.235,8.))
	for y in [10.5,11.2]:
		var p := Vector3(mast.x-1.246,y-DATUM,mast.z)
		site.box(p,Vector3(1.481,.502,.201),METAL)
		sign_id(signs,11 if y>11. else 12,p+Vector3.BACK*.147,Vector2(1.45,.47))

func conditions(state: Dictionary) -> void:
	var panel: Dictionary = state.get("panel",{})
	head = clampf(float(panel.get("head",8.4)),7.,12.)
	flood.position.y = head - DATUM
	var index := clampi(int(panel.get("gate",0)),0,3)
	if index != selected:
		selected = index
		for i in range(3):
			var lift := selected == i+1
			gates[i].position.y = 6.45 if lift else .0
			beacons[i].visible = lift
		water.set_shader_parameter("spill_x",CENTERS[selected-1] if selected else -100.)
