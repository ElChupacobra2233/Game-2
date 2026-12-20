extends "res://storm/relay/site.gd"
## East Ridge, 2,405 ft. Both relay status lamps remain identifiable by height
## and their fixed stencils even when seen through the monochrome tape chain.

var upper: MeshInstance3D
var lower: MeshInstance3D
var transmitter := false
var backup := false

func model() -> void:
	eye = Vector3(6.2,9.91,21.15)
	aim = Vector3(.28,11.62,.0)
	fov = 38.
	_lattice()
	_dish(Vector3(-1.67,12.41,-.36),-1.29,.96)
	_dish(Vector3(1.82,6.18,.31),1.17,.81)
	_platform(8.64,1.834)
	_platform(15.,1.337)
	upper = _beacon(Vector3(.58,15.84,1.495),21)
	lower = _beacon(Vector3(.79,9.48,1.991),22)
	# Lateral antennas and coax feeds. The ladder rises through both galleries.
	for s in [-1.,1.]:
		for y in [13.31,14.61]:
			site.bar(Vector3(s*.57,y,.05),Vector3(s*1.863,y,.05),.067,ZINC)
		site.rod(Vector3(s*1.687,12.91,.05),Vector3(s*1.687,16.239,.05),.079,WHITE)
		site.rod(Vector3(s*1.753,12.24,.05),Vector3(s*1.753,13.16,.05),.036,METAL)
		site.cable(Vector3(s*1.753,12.24,.05),Vector3(.19,11.935,.67),.36,.046,INK)
		site.bar(Vector3(s*.226,.01,.926),Vector3(s*.226,15.2,.926),.059,ZINC)
		site.cable(Vector3(s*.43,14.87,.38),Vector3(26.*s,.0,3.2),.366,.057,METAL,18)
	for i in range(46):
		site.bar(Vector3(-.216,.331*i,.926),Vector3(.216,.331*i,.926),.045,ZINC)
	for i in range(4):
		var x := -.72+i*.093
		site.bar(Vector3(x,.0,-.06),Vector3(x,15.,-.06),.072,INK)
	site.rod(Vector3(.0,15.,.0),Vector3(.0,20.11,.0),.085,ZINC,10,.051)
	site.rod(Vector3(.0,16.52,.0),Vector3(.0,18.19,.0),.152,WHITE)
	# A second ridge-top antenna in the distance, with sagging feed runs.
	var base := Vector3(-7.68,3.61,-8.84)
	site.rod(base,base+Vector3.UP*9.45,.246,PINE,10,.119)
	site.box(base+Vector3.UP*8.786,Vector3(3.486,.167,.149),PINE)
	for dx in [-1.33,-.92,.92,1.33]:
		var p := base+Vector3(dx,9.137,.0)
		site.rod(p-Vector3.UP*.379,p,.069,METAL)
		site.cable(p,p+Vector3(-7.35,-.976,12.881),.841,.051,INK,14)
		site.cable(p,p+Vector3(13.,.671,-11.6),1.375,.051,INK,14)
	var station := Vector3(2.622,3.033,-.082)
	site.box(station,Vector3(5.524,6.045,4.781),METAL)
	for i in range(28):
		site.box(station+Vector3(-2.616+.19*i,.0,2.413),Vector3(.066,6.04,.065),ZINC)
	site.box(station+Vector3.UP*3.065,Vector3(5.946,.16,5.191),ZINC)
	sign_id(signs,23,station+Vector3(.24,2.455,2.514),Vector2(2.71,.677))
	area_light(Vector3(2.16,6.858,3.914),ORANGE,3.66,9.85)
	area_light(Vector3(-2.176,14.82,2.466),CYAN,2.61,7.51)
	halo(Vector3(2.16,6.018,2.69),ORANGE,2.75)

func _lattice() -> void:
	var prev: Array[Vector3] = []
	for i in range(11):
		var size := 1.486-.089*i
		var ring: Array[Vector3] = []
		for side in [Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
			ring.append(Vector3(side.x*size,i*1.51,side.y*size))
		for j in range(4):
			var k := (j+1)%4
			var color := WHITE if (i/2)%2 else RED
			site.bar(ring[j],ring[k],.082,color)
			site.box(ring[j],Vector3(.227,.251,.203),METAL)
			if i:
				site.bar(prev[j],ring[j],.135,color)
				site.bar(prev[j],ring[k],.068,color)
				site.bar(prev[k],ring[j],.068,color)
		prev = ring

func _platform(y: float, width: float) -> void:
	site.box(Vector3(0.,y,0.),Vector3(2.*width,.148,2.*width),METAL)
	for i in range(4):
		var rot := Basis(Vector3.UP,.5*PI*i)
		for j in range(4):
			var post := rot * Vector3(-width+j*width*.5,y,width)
			site.rod(post,post+Vector3.UP*.98,.034,ZINC)
			if j%2 == 0:
				site.bar(post,post+rot*Vector3(.0,-.82,-.736),.064,METAL)
		for h in [.49,.98]:
			site.bar(rot*Vector3(-width,y+h,width),rot*Vector3(width,y+h,width),.054,ZINC)
		site.box(rot*Vector3(0.,y+.088,width),Vector3(2.*width,.161,.047),ROAD,rot)

func _beacon(p: Vector3, code: int) -> MeshInstance3D:
	site.box(p+Vector3(0.,-.422,0.),Vector3(.167,.865,.141),METAL)
	site.box(p+Vector3(.0,-.251,.03),Vector3(.683,.139,.599),INK)
	site.rod(p-Vector3.UP*.197,p+Vector3.UP*.204,.195,RED,14)
	site.rod(p+Vector3.UP*.216,p+Vector3.UP*.292,.262,INK,14)
	var plaque := p+Vector3(-1.157,-.192,.015)
	site.box(plaque,Vector3(1.31,.664,.083),ZINC)
	sign_id(signs,code,plaque+Vector3.BACK*.049,Vector2(1.293,.65))
	return signal_lamp(p+Vector3.BACK*.115,Color("ff824c"),.214)

func _dish(p: Vector3, yaw: float, r: float) -> void:
	var axis := Basis(Vector3.UP,yaw)*Vector3.BACK
	site.bar(Vector3(.0,p.y,.0),p,.199,METAL)
	site.rod(p,p+axis*.34,r*.224,METAL,16,r*.958)
	site.rod(p+axis*.34,p+axis*.429,r,WHITE,20)
	site.rod(p+axis*.428,p+axis*.953,.054,METAL)
	site.rod(p+axis*.921,p+axis*1.102,.139,WHITE)
	for i in range(3):
		var angle := TAU*i/3.
		var base := p+axis*.421+Basis(Vector3.UP,yaw)*Vector3(cos(angle),sin(angle),.0)*r
		site.bar(base,p+axis*.982,.034,METAL)

func conditions(state: Dictionary) -> void:
	var flags: Dictionary = state.get("flags",{})
	transmitter = flags.get("beacon_upper",false)
	backup = flags.get("beacon_lower",false)

func pulse(t: float, reduced: bool) -> void:
	# Long warm-up and decay from incandescent warning lamps. The dim
	# interval leaves a faint filament so a freeze frame is still unambiguous.
	_blink(upper,transmitter,t*2.61,reduced)
	_blink(lower,backup,t*2.09+PI*.84,reduced)

func _blink(lamp: MeshInstance3D, active: bool, phase: float, reduced: bool) -> void:
	lamp.visible = active
	if not active:
		return
	var power := 1. if reduced else .19+.81*smoothstep(-.48,.51,cos(phase))
	var bulb := lamp.material_override as StandardMaterial3D
	bulb.emission_energy_multiplier = 2.2*power
	var glow := lamp.get_child(0) as MeshInstance3D
	glow.material_override.set_shader_parameter("strength",power*2.47)
