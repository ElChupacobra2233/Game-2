extends "res://storm/relay/site.gd"
## Viewed from the weigh-house roof. Four unpowered reefers, the west sand
## drag, and a fruit truck on Low Road. The line is single-track standard gauge.

const TRACK := -1.33
const START := 2870.
const IMPACT := 3410.
const FRUIT := Color("a53f2a")
const BOX := Color("b99b67")
const PAINT := Color("407d79")
var train: MeshInstance3D
var trailing: MeshInstance3D
var debris: MeshInstance3D
var truck: MeshInstance3D
var shadow: MeshInstance3D
var barrier: MeshInstance3D
var lamps: Array[MeshInstance3D] = []
var held: MeshInstance3D
var warning := false
var clear := false
var wreck := false
var inundated := false

func model() -> void:
	eye = Vector3(5.17,6.11,14.33)
	aim = Vector3(-.47,1.741,-1.51)
	fov = 47.4
	_yard()
	_warehouse()
	_crossing()
	_points()
	_reefers()
	_flatbed()
	var key := Vector3(-4.16,6.63,-4.48)
	area_light(key,ORANGE,4.36,15.87)
	area_light(Vector3(2.28,4.42,3.61),CYAN,3.17,11.55)
	area_light(Vector3(-1.46,6.72,-12.75),CYAN,3.49,12.92)
	area_light(Vector3(4.93,4.251,-6.21),ORANGE,3.36,9.024)
	channel_surface(key,ORANGE)

func _yard() -> void:
	site.box(Vector3(.0,-.361,-5.01),Vector3(53.,.254,38.),SAND)
	site.box(Vector3(.0,-.177,.0),Vector3(53.,.408,6.62),METAL)
	for s in [-1.,1.]:
		site.box(Vector3(0.,.034,s*3.167),Vector3(48.,.023,.126),WHITE)
		site.box(Vector3(TRACK+6.43*s,.034,.0),Vector3(.233,.023,5.12),WHITE)
		for k in range(4):
			site.box(Vector3(TRACK+s*(4.21+k*4.06),.034,.0),Vector3(2.32,.024,.122),ROAD)
	# Main rails and plank crossing, plus a second switch leading to sand.
	for x in [-.7175,.7175]:
		var p := Vector3(TRACK+x,.032,.0)
		site.box(p+Vector3.FORWARD*22.,Vector3(.089,.108,72.),ZINC)
		site.box(p+Vector3(.0,-.061,-22.),Vector3(.179,.065,72.),METAL)
		site.bar(p+Vector3.FORWARD*15.,p+Vector3(-4.441,.0,-3.521),.084,ZINC)
		site.box(p+Vector3(.0,.012,.0),Vector3(.317,.063,6.82),INK)
	for k in range(75):
		site.box(Vector3(TRACK,-.092,11.-k*.785),Vector3(2.478,.139,.246),PINE)
	for k in range(6):
		site.box(Vector3(TRACK-.465+k*.186,.059,.0),Vector3(.173,.04,6.54),PINE)
	for k in range(14):
		site.box(Vector3(TRACK-.302*k,-.102,-14.56+k*.775),Vector3(2.521,.14,.239),PINE,Basis(Vector3.UP,-.369))
	var pit := Vector3(-6.017,.147,-4.24)
	site.box(pit,Vector3(3.931,.679,1.667),BOX,Basis(Vector3.UP,-.38))
	for i in range(19):
		var p := pit+Vector3(rand(-1.57,1.56),rand(.141,.494),rand(-.413,.341))
		site.rod(p,p+Vector3.UP*.52,rand(.38,.83),SAND,8,.124)
	# A lineman's pole and a single sodium lamp behind the stop.
	var bulb := Vector3(-4.16,6.67,-4.48)
	site.rod(Vector3(-5.79,-.26,-4.58),Vector3(-5.79,7.08,-4.58),.144,PINE,9,.091)
	site.bar(Vector3(-5.79,6.96,-4.58),bulb+Vector3.UP*.171,.112,METAL)
	site.box(bulb+Vector3.UP*.111,Vector3(.64,.13,.556),INK)
	signal_lamp(bulb,ORANGE,.151)
	for i in range(3):
		var p := Vector3(-5.78,5.91-i*.197,-4.72)
		site.cable(p,p+Vector3(19.,1.228,-5.84),.834,.029,INK,18)

func _warehouse() -> void:
	var front := Vector3(7.84,.0,-8.67)
	site.box(front+Vector3(.0,2.66,-8.49),Vector3(11.94,5.68,16.98),SAND)
	for k in range(44):
		site.box(front+Vector3(-5.84+k*.27,2.63,.027),Vector3(.087,5.73,.072),ZINC)
	site.box(front+Vector3(.0,5.54,-8.41),Vector3(12.551,.136,17.51),ZINC)
	site.box(front+Vector3(.0,3.585,.791),Vector3(12.28,.155,1.788),METAL)
	site.box(front+Vector3(.0,.356,.91),Vector3(12.18,1.162,1.967),METAL)
	site.box(front+Vector3(.0,.847,1.91),Vector3(12.179,.144,.081),ROAD)
	var fascia := front+Vector3(-2.792,4.623,.098)
	site.box(fascia,Vector3(5.971,1.339,.181),INK)
	sign_id(signs,2,fascia+Vector3.BACK*.098,Vector2(5.856,1.298))
	for i in range(4):
		var door := front+Vector3(-4.377+i*2.951,2.161,.083)
		site.box(door,Vector3(2.52,2.466,.058),INK)
		for k in range(11):
			site.box(door+Vector3(.0,-1.118+.212*k,.033),Vector3(2.389,.201,.059),METAL)
		site.box(door+Vector3(.0,.221,.084),Vector3(2.194,.36,.067),GLASS)
		for s in [-1.,1.]:
			site.box(door+Vector3(.437*s,.221,.116),Vector3(.046,.427,.069),ZINC)
			site.box(door+Vector3(1.221*s,-1.63,1.94),Vector3(.129,.674,.145),INK)
	for i in range(8):
		var p := Vector3(3.12+(i%5)*1.23,.338+(i/5)*.808,-5.51)
		_bin(site,p)
	site.box(Vector3(2.283,.665,-4.996),Vector3(.251,1.751,.251),ROAD)

func _bin(batch: Batch, p: Vector3) -> void:
	batch.box(p,Vector3(1.165,.716,1.019),PINE)
	for i in range(4):
		batch.box(p+Vector3(.0,-.271+.182*i,.0),Vector3(1.204,.138,1.069),BOX)
	for s in [-1.,1.]:
		batch.box(p+Vector3(.521*s,.0,.556),Vector3(.094,.781,.067),SAND)

func _crossing() -> void:
	var pole := Vector3(-4.01,.0,3.711)
	site.rod(pole-Vector3.UP*.27,pole+Vector3.UP*4.384,.103,ZINC,10)
	site.box(pole+Vector3.UP*.515,Vector3(.493,1.478,.45),METAL)
	site.box(pole+Vector3.UP*2.812,Vector3(1.537,.096,.18),ZINC)
	var x := pole+Vector3(.0,3.792,.146)
	for s in [-1.,1.]:
		var p: Vector3 = x+Vector3.BACK*.06*s
		var turn := Basis(Vector3.UP,.533)*Basis(Vector3.BACK,.532*s)
		site.box(p,Vector3(2.317,.348,.051),WHITE,turn)
		sign_id(signs,0 if s<.0 else 1,p+turn.z*.031,Vector2(2.308,.342),turn)
		var lamp := pole+Vector3(.62*s,2.866,.165)
		var axis := Vector3(.53,.0,.85)
		site.rod(lamp-axis*.087,lamp+axis*.084,.337,INK,16)
		site.rod(lamp+axis*.082,lamp+axis*.178,.182,RED,14)
		lamps.append(signal_lamp(lamp+axis*.203,Color("ff6f35"),.163))
	var interlock := pole+Vector3(.0,1.652,.241)
	site.box(interlock,Vector3(.615,.898,.316),INK,Basis(Vector3.UP,.53))
	sign_id(signs,3,interlock+Vector3(.11,-.257,.181),Vector2(.622,.22),Basis(Vector3.UP,.53))
	held = signal_lamp(interlock+Vector3(.131,.096,.187),STEADY,.143)
	var arm := Batch.new()
	arm.box(Vector3(.0,.0,-1.799),Vector3(.149,.194,3.742),WHITE)
	for i in range(5):
		arm.box(Vector3(.0,.0,-.248-.733*i),Vector3(.159,.202,.35),RED)
	barrier = add(arm.mesh(),"Crossing arm",wet,pole+Vector3(.276,.994,.0))

func _points() -> void:
	# Left triangle for the sand drag, white diamond for through traffic.
	var base := Vector3(4.723,.498,3.636)
	site.box(base+Vector3.UP*.253,Vector3(1.612,2.027,.617),METAL)
	site.box(base+Vector3.UP*1.03,Vector3(1.694,.142,.713),ROAD)
	site.box(base+Vector3.UP*1.427,Vector3(1.634,.724,.193),INK)
	for s in [-1.,1.]:
		var p := base+Vector3(.408*s,1.397,.118)
		if s < .0:
			var a := p+Vector3.UP*.289
			site.quad(a,p+Vector3(.329,-.206,.0),p+Vector3(-.329,-.206,.0),a,ROAD)
		else:
			site.box(p,Vector3(.382,.382,.037),WHITE,Basis(Vector3.BACK,.785))
		site.rod(p+Vector3(.0,.077,-.204),p+Vector3(.0,.661,-.242),.043,INK)
		site.rod(p+Vector3(-.094,.658,-.239),p+Vector3(.094,.658,-.239),.071,RED)
	site.box(base+Vector3(.0,.64,.334),Vector3(1.286,.459,.048),INK)
	sign_id(signs,6,base+Vector3(.0,.64,.368),Vector2(1.17,.391))

func _reefers() -> void:
	var b := Batch.new()
	for k in range(4):
		var p := Vector3(.0,.0,-k*11.928)
		b.box(p+Vector3(.0,2.631,-5.786),Vector3(2.987,3.572,11.561),Color("8f6550"))
		b.box(p+Vector3(.0,4.461,-5.786),Vector3(3.11,.16,11.678),ZINC)
		b.box(p+Vector3(.0,.912,-5.747),Vector3(2.74,.334,11.639),INK)
		b.box(p+Vector3(.0,.938,.19),Vector3(.347,.192,.646),RUBBER)
		for j in range(16):
			b.box(p+Vector3(.0,1.266+j*.204,.046),Vector3(2.941,.111,.106),SAND)
			b.box(p+Vector3(1.491,2.759,-.118-j*.766),Vector3(.123,3.364,.094),SAND)
		for s in [-1.,1.]:
			b.box(p+Vector3(1.42*s,2.689,.105),Vector3(.133,3.42,.099),METAL)
			for z in [-.814,-2.441,-8.616,-10.39]:
				var axle := p+Vector3(.711*s,.489,z)
				b.rod(axle-Vector3.RIGHT*.092,axle+Vector3.RIGHT*.092,.446,INK,10)
		b.box(p+Vector3(.0,3.683,.129),Vector3(1.558,.427,.042),INK)
		b.box(p+Vector3(-.016,3.676,.164),Vector3(1.373,.231,.023),WHITE)
		b.rod(p+Vector3(.787,2.614,.166),p+Vector3(.787,2.614,.264),.237,INK,11)
		b.rod(p+Vector3(.787,2.614,.267),p+Vector3(.787,2.614,.3),.142,SAND,10)
		if k==0:
			train = add(b.mesh(),"Leading car",wet)
			b = Batch.new()
	trailing = add(b.mesh(),"Coupled cars",wet)

func _flatbed() -> void:
	var b := Batch.new()
	b.box(Vector3(.0,.776,.0),Vector3(6.118,.258,1.91),INK)
	b.box(Vector3(-.988,1.021,.0),Vector3(4.18,.221,2.198),PINE)
	b.box(Vector3(1.776,1.412,.0),Vector3(1.417,1.329,2.21),PAINT)
	b.box(Vector3(1.771,2.33,.0),Vector3(1.356,.806,2.167),GLASS)
	b.box(Vector3(1.749,2.757,.0),Vector3(1.59,.117,2.312),PAINT)
	b.box(Vector3(2.862,1.221,.0),Vector3(.952,1.054,2.131),PAINT)
	b.box(Vector3(3.386,1.283,.0),Vector3(.13,.621,1.466),INK)
	b.box(Vector3(3.439,.794,.0),Vector3(.152,.208,2.277),ZINC)
	for s in [-1.,1.]:
		for x in [1.183,2.33]:
			b.box(Vector3(x,2.296,1.041*s),Vector3(.127,.879,.126),PAINT)
		b.box(Vector3(1.42,1.791,1.114*s),Vector3(.213,.077,.057),INK)
		b.box(Vector3(2.169,2.162,1.321*s),Vector3(.161,.313,.178),RUBBER)
		b.box(Vector3(3.366,1.316,.869*s),Vector3(.073,.245,.263),WHITE)
		for x in [-2.19,2.45]:
			var hub := Vector3(x,.551,1.017*s)
			b.rod(hub-Vector3.BACK*.276*s,hub+Vector3.BACK*.121*s,.487,RUBBER,14)
			b.rod(hub+Vector3.BACK*.124*s,hub+Vector3.BACK*.159*s,.223,SAND,12)
		for k in range(3):
			var p := Vector3(-2.29+k*1.282,1.485,.548*s)
			_bin(b,p)
			b.box(p+Vector3.UP*.366,Vector3(1.158,.071,.982),FRUIT)
			for j in range(17):
				var top := p+Vector3(rand(-.49,.49),rand(.38,.482),rand(-.46,.46))
				b.rod(top-Vector3.UP*.051,top+Vector3.UP*.031,.072,FRUIT,5,.038)
	truck = add(b.mesh(),"Hugo's flatbed",wet)
	shadow = contact(Transform3D.IDENTITY,Vector2(7.361,3.879))
	var spill := Batch.new()
	for i in range(66):
		var p := Vector3(rand(-3.667,2.705),rand(-.019,.024),rand(4.983,5.445)+rand(-.721,1.418))
		spill.rod(p-Vector3.UP*.063,p+Vector3.UP*.039,.077,FRUIT,5,.042)
	debris = add(spill.mesh(),"Scattered apples",wet)

func conditions(state: Dictionary) -> void:
	var flags: Dictionary = state.get("flags",{})
	var t := float(state.get("time",.0))
	var result: String = state.get("results",{}).get("spur","")
	clear = flags.get("spur_clear",false) or result == "saved"
	wreck = not clear and (result == "lost" or t >= IMPACT)
	warning = flags.get("train",false) and not clear and not wreck
	held.visible = clear
	barrier.rotation.x = .0 if wreck else 1.45
	if warning:
		barrier.rotation.x *= 1.-smoothstep(START,START+4.75,t)
	var progress := clampf((t-START)/(IMPACT-START),.0,1.)
	# The hitch is half a metre ahead of the railcar face. Keep it
	# behind the fruit bins until the accident actually happens.
	var ahead := -17. + 16.41*pow(progress,2.43)
	train.rotation.y = -.358 if clear else .0
	train.position = Vector3(-5.437,.0,-4.817) if clear else Vector3(TRACK,.0,ahead if warning else -17.)
	truck.position = Vector3(7.889,.0,1.09) if clear else Vector3(-.572,.0,1.15)
	truck.rotation = Vector3.ZERO
	if not clear and not warning and not wreck:
		truck.position.x = -9.33
	debris.visible = wreck
	if wreck:
		train.position.z = 1.74
		truck.position = Vector3(.768,.113,2.927)
		truck.rotation = Vector3(.27,.376,-.086)
	# The lead car can turn into the drag. The three cars behind it stay
	# on the tangent, instead of passing through the warehouse.
	trailing.position = Vector3(TRACK,.0,-4.053) if clear else train.position
	shadow.position = Vector3(truck.position.x,.106,truck.position.z)
	shadow.rotation.y = truck.rotation.y
	# Low Road stands slightly above the yard. A mill release (or the
	# failed crest) overtops its crown. Otherwise rails and paint stay
	# legible even at the last crest. Follow the dispatch road report.
	inundated = flags.get("spur_wet",flags.get("mill_wet",false))
	var stage := clampf(inverse_lerp(6.43,7.86,float(state.get("water",2.1))),.0,1.)
	flood.position.y = lerpf(.275,.561,stage) if inundated else lerpf(-.153,.006,stage)
	debris.position.y = flood.position.y

func pulse(t: float, reduced: bool) -> void:
	for i in range(lamps.size()):
		lamps[i].visible = warning and (reduced or i == int(t*1.57)%2)
