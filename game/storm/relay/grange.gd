extends "res://storm/relay/site.gd"
## East Bank evacuation shelter. The bus and damage are separate observations.

const YELLOW := Color("e4a22e")
const PLANK := Color("b6aa8b")
const TREAD := Color("53504a")
const CHAR := Color("231e18")
const EAST := Vector3(3.68,4.84,-2.88)
var coach: Array[MeshInstance3D] = []
var burned: Array[MeshInstance3D] = []
var intact: Array[MeshInstance3D] = []
var burn_light: OmniLight3D
var waiting := preload("res://storm/relay/waiting.gd").new()

func model() -> void:
	eye = Vector3(7.41,5.51,18.74)
	aim = Vector3(-.68,2.83,-2.11)
	fov = 37.5
	_hall()
	_porch()
	_drive()
	_school_bus()
	_damage()
	var bulb := Vector3(1.79,3.51,-1.26)
	area_light(bulb,ORANGE,2.26,8.91)
	area_light(Vector3(-4.48,5.33,2.97),CYAN,2.89,12.11)
	area_light(Vector3(6.41,5.17,-.36),ORANGE,2.08,8.34)
	signal_lamp(bulb,ORANGE,.088)
	channel_surface(bulb,ORANGE)

func _hall() -> void:
	var front := Vector3(0.,.0,-3.)
	site.box(front+Vector3(.0,2.997,-8.),Vector3(12.2,6.11,16.),PLANK)
	for i in range(44):
		var y := .09+i*.139
		site.box(front+Vector3(.0,y,.02),Vector3(12.2,.035,.061),SAND)
		site.box(front+Vector3(6.116,y,-8.),Vector3(.061,.035,16.),SAND)
	for s in [-1.,1.]:
		var eave := front+Vector3(s*6.65,5.89,.0)
		var ridge := front+Vector3(.0,8.36,.0)
		site.quad(eave,ridge,ridge-Vector3.BACK*17.,eave-Vector3.BACK*17.,METAL)
		site.quad(eave,ridge,front+Vector3(.0,5.89,.0),eave,PLANK)
		site.bar(eave+Vector3.BACK*.34,ridge+Vector3.BACK*.34,.192,WHITE)
		site.bar(eave,eave-Vector3.BACK*17.22,.197,METAL)
		site.bar(front+Vector3(6.121*s,.0,.029),front+Vector3(6.121*s,6.163,.029),.153,WHITE)
		site.box(front+Vector3(s*6.06,3.12,.171),Vector3(.091,6.024,.113),ZINC)
		var lamp := front+Vector3(s*5.189,3.16,.111)
		site.box(lamp,Vector3(.216,.368,.228),METAL)
		site.box(lamp+Vector3.UP*.173,Vector3(.277,.069,.251),INK)
		for y in [1.741,4.84]:
			if s > .0:
				if y<4.:
					waiting.build(self,Vector3(3.68,y,-2.88))
				continue
			_window(site,Vector3(3.68*s,y,-2.88),METAL if y>4. else GLASS)
	for i in range(4):
		var at := Vector3(6.16,2.18,-5.14-i*3.49)
		site.box(at,Vector3(.106,2.39,1.33),WHITE)
		site.box(at+Vector3.RIGHT*.066,Vector3(.061,2.239,1.189),GLASS)
		site.box(at+Vector3.RIGHT*.098,Vector3(.051,.057,1.203),WHITE)
	site.box(front+Vector3(.0,6.064,.109),Vector3(12.73,.172,.135),WHITE)
	for k in range(7):
		site.box(front+Vector3(.0,6.41+k*.123,.104),Vector3(1.03,.071,.073),INK)
	var fascia := front+Vector3(.0,5.16,.126)
	site.box(fascia,Vector3(4.98,1.116,.19),METAL)
	sign_id(signs,16,fascia+Vector3.BACK*.098,Vector2(4.831,1.006))
	var center := front+Vector3(.0,1.91,.061)
	site.box(center,Vector3(2.717,2.79,.11),WHITE)
	for s in [-1.,1.]:
		var door := center+Vector3(s*.625,.0,.084)
		site.box(door,Vector3(1.223,2.684,.105),Color("324b43"))
		site.box(door+Vector3(.0,.398,.076),Vector3(.889,1.486,.057),GLASS)
		site.box(door+Vector3(.0,-.247,.122),Vector3(1.08,.098,.075),ZINC)
		site.box(door+Vector3(.0,-1.057,.073),Vector3(1.19,.335,.061),SAND)

func _window(batch: Batch, p: Vector3, pane: Color) -> void:
	batch.box(p,Vector3(1.698,1.949,.156),WHITE)
	batch.box(p+Vector3.BACK*.093,Vector3(1.514,1.797,.061),pane)
	batch.box(p+Vector3.BACK*.138,Vector3(.071,1.832,.066),WHITE)
	batch.box(p+Vector3.BACK*.138,Vector3(1.565,.078,.066),WHITE)
	batch.box(p+Vector3(.0,-.97,.084),Vector3(1.912,.086,.289),WHITE)

func _porch() -> void:
	site.box(Vector3(0.,.298,-1.919),Vector3(5.078,.59,2.167),TREAD)
	site.box(Vector3(0.,3.637,-1.835),Vector3(5.402,.152,2.531),METAL)
	site.box(Vector3(0.,3.687,-.511),Vector3(5.441,.314,.129),WHITE)
	site.box(Vector3(0.,3.728,-.451),Vector3(3.703,.869,.114),SAND)
	sign_id(signs,17,Vector3(0.,3.728,-.386),Vector2(3.672,.831))
	for i in range(4):
		var p := Vector3(.0,.058+i*.143,.203-i*.276)
		site.box(p,Vector3(3.8,.154,.281),SAND)
		site.box(p+Vector3(.0,.062,.134),Vector3(3.81,.046,.031),ROAD)
	for s in [-1.,1.]:
		var post := Vector3(2.31*s,.46,-.911)
		site.box(post+Vector3.UP*1.525,Vector3(.141,3.386,.142),WHITE)
		site.bar(post+Vector3.UP*2.356,post+Vector3(-s*.68,3.183,.0),.086,WHITE)
		var foot := Vector3(1.815*s,.0,.26)
		var rail := foot+Vector3(.0,1.57,-1.517)
		site.rod(foot,foot+Vector3.UP*.99,.041,METAL)
		site.rod(foot+Vector3.UP*.99,rail,.041,METAL)
		site.rod(rail,rail+Vector3.FORWARD*1.22,.041,METAL)
		# Low stacks of canvas bags hold the slope beside the stair.
		for j in range(9):
			var h := .088+(j/5)*.159
			var center := Vector3(s*(2.39+(j%5)*.74+(j/5)*.34),h,-.46+rand(-.09,.064))
			site.rod(center-Vector3.RIGHT*.31,center+Vector3.RIGHT*.31,.186,PLANK,7,.17)

func _drive() -> void:
	site.box(Vector3(0.,-.332,-8.7),Vector3(51.,.667,31.982),TREAD)
	site.box(Vector3(0.,-.136,1.124),Vector3(24.,.388,2.86),SAND)
	site.box(Vector3(.0,.041,2.581),Vector3(24.,.052,.218),WHITE)
	for k in range(6):
		site.box(Vector3(-12.+k*4.66,.011,6.419),Vector3(2.526,.017,.164),ROAD)
	for s in [-1.,1.]:
		var p := Vector3(s*9.38,.0,-1.02)
		site.rod(p,p+Vector3.UP*8.619,.149,PINE,8,.089)
		site.box(p+Vector3.UP*8.14,Vector3(.122,.159,2.44),PINE)
		if s<0:
			for z in [-.79,0.,.79]:
				site.cable(p+Vector3(.0,8.26,z),p+Vector3(18.76,8.26,z),.73,.029,INK,15)

func _school_bus() -> void:
	var b := Batch.new()
	var tag := Batch.new()
	var pose := Transform3D(Basis(Vector3.UP,-.052),Vector3(-5.57,.013,4.07))
	b.local = pose
	tag.local = pose
	b.box(Vector3(-.561,1.184,0.),Vector3(8.67,1.06,2.428),YELLOW)
	b.box(Vector3(-.61,.649,0.),Vector3(8.711,.296,2.378),INK)
	b.box(Vector3(-.18,.491,0.),Vector3(9.615,.36,1.71),RUBBER)
	b.box(Vector3(-.621,2.24,0.),Vector3(8.526,1.111,2.311),GLASS)
	b.box(Vector3(-.584,2.892,0.),Vector3(8.646,.398,2.369),YELLOW)
	b.box(Vector3(-.584,3.13,0.),Vector3(8.56,.143,2.048),YELLOW)
	b.box(Vector3(-.584,3.213,0.),Vector3(8.43,.084,1.52),PLANK)
	b.box(Vector3(4.314,1.196,.0),Vector3(1.532,1.05,2.128),YELLOW)
	b.box(Vector3(5.086,1.221,.0),Vector3(.067,.739,1.438),RUBBER)
	b.box(Vector3(5.131,.648,.0),Vector3(.153,.289,2.444),INK)
	for k in range(6):
		b.box(Vector3(5.142,.983+k*.098,.0),Vector3(.041,.031,1.38),ZINC)
	for s in [-1.,1.]:
		for x in [-3.312,3.848]:
			var hub := Vector3(x,.536,1.141*s)
			b.rod(hub-Vector3.BACK*.249*s,hub+Vector3.BACK*.132*s,.544,RUBBER,14)
			b.rod(hub+Vector3.BACK*.136*s,hub+Vector3.BACK*.179*s,.276,METAL,12)
			b.rod(hub+Vector3.BACK*.181*s,hub+Vector3.BACK*.235*s,.139,INK,8)
		for i in range(11):
			b.box(Vector3(-4.795+i*.835,2.187,1.161*s),Vector3(.094,1.229,.089),YELLOW)
		for h in [.823,1.082,1.649,2.204,2.714]:
			b.box(Vector3(-.558,h,1.219*s),Vector3(8.591,.064,.037),INK)
		b.box(Vector3(5.09,1.324,.907*s),Vector3(.072,.236,.275),WHITE)
		b.box(Vector3(3.689,2.229,.936*s),Vector3(.078,1.114,.081),YELLOW)
		b.rod(Vector3(3.702,2.927,.927*s),Vector3(3.798,2.927,.927*s),.102,RED)
		b.bar(Vector3(3.331,2.584,1.118*s),Vector3(3.719,2.382,1.496*s),.042,INK)
		b.box(Vector3(3.736,2.313,1.512*s),Vector3(.149,.316,.159),INK)
	b.box(Vector3(3.686,2.236,.0),Vector3(.064,1.123,.071),YELLOW)
	for i in range(2):
		var z := .094+i*.477
		b.bar(Vector3(3.715,1.812,z),Vector3(3.715,2.481,z-.441),.029,INK)
	sign_id(tag,18,Vector3(3.75,2.934,0.),Vector2(1.552,.362),Basis(Vector3.UP,PI*.5))
	sign_id(tag,19,Vector3(-1.038,1.367,1.225),Vector2(3.185,.432))
	sign_id(tag,20,Vector3(2.714,1.317,1.226),Vector2(1.16,.452))
	coach.append(contact(pose,Vector2(11.89,4.621)))
	coach.append(add(b.mesh(),"Route seven",wet))
	coach.append(add(tag.mesh(),"District livery",letters))

func _damage() -> void:
	var before := Batch.new()
	_window(before,EAST,Color("6b6547"))
	intact.append(add(before.mesh(),"Upper sash",wet))
	burn_light = area_light(EAST+Vector3.BACK*.33,ORANGE,.21,2.86)
	var after := Batch.new()
	after.box(EAST,Vector3(1.841,2.045,.159),CHAR)
	after.box(EAST+Vector3.BACK*.098,Vector3(1.513,1.767,.091),Color("080b0d"))
	after.box(EAST+Vector3(.09,.593,.168),Vector3(.068,.48,.115),CHAR,Basis(Vector3.BACK,.179))
	for i in range(13):
		var p := EAST+Vector3(-.844+i*.143,.612,.166)
		after.bar(p,p+Vector3(rand(-.36,.09),rand(.32,1.288),.1),rand(.056,.151),CHAR)
	after.bar(EAST+Vector3(-.716,.0,.161),EAST+Vector3(.173,-.439,.246),.074,CHAR)
	burned.append(add(after.mesh(),"Burn through",wet))
	for moving in [false,true]:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(3.07,5.18) if moving else Vector2(4.554,3.617)
		var ash := ShaderMaterial.new()
		ash.shader = preload("res://storm/relay/scorch.gdshader")
		ash.set_shader_parameter("weather",WEATHER)
		ash.set_shader_parameter("smoke",moving)
		var center := EAST+Vector3(-.31,2.49,.544) if moving else EAST+Vector3(-.055,.67,.138)
		burned.append(add(sheet,"Residual smoke" if moving else "Soot",ash,center))

func conditions(state: Dictionary) -> void:
	var flags: Dictionary = state.get("flags",{})
	for item in coach:
		item.visible = flags.get("bus_at_grange",false)
	var lost: bool = flags.get("grange_burned",false)
	waiting.occupied(flags.get("grange_waiting",false),lost)
	for item in intact:
		item.visible = not lost
	burn_light.visible = not lost
	for item in burned:
		item.visible = lost
	flood.position.y = clampf(float(state.get("water",2.1))-8.33,-.36,.47)

func pulse(t: float, _reduced: bool) -> void:
	waiting.pulse(t)
