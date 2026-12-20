extends "res://storm/workwear.gd"
## Mari Peck, telephone apprentice. The pose and walk are functions of
## dispatch time so the player can leave, return and reload mid-rescue.
## Local +Z faces forward. All positions given in metres from the boots.

const PVC := Color("c4672e")
const YOKE := Color("dd772b")
const STRIPE := Color("d8dfb9")
const DUCK := Color("414540")
const RUBBER := Color("21242a")
const BELT := Color("44352e")
const BUCKLE := Color("a39c80")
const HAIR := Color("2a2119")
const SKIN := Color("ac7154")
const GLOVE := Color("865939")
const HARD_HAT := Color("eed994")
const GRIP := Vector3(.179,1.426,.14)

var root := Node3D.new()
var body: MeshInstance3D
var head: MeshInstance3D
var upper: Array[MeshInstance3D] = []
var lower: Array[MeshInstance3D] = []
var legs: Array[MeshInstance3D] = []
var _world
var _cloth: Material

func build(world) -> void:
	_world = world
	_cloth = world._weather("oilcloth",true)
	world._coats.append(_cloth)
	_cloth.set_shader_parameter("electricity",world._electricity)
	root.name = "Mari Peck"
	world._scenery.add_child(root)
	_jacket()
	body = _finish("Rain shell")
	_helmet()
	head = _finish("Hard hat")
	for s: float in [-1.,1.]:
		_leg(s)
		legs.append(_finish("Waders"))
		_sleeve()
		upper.append(_finish("Shoulder"))
		_glove()
		lower.append(_finish("Cuff"))

func _finish(label: String) -> MeshInstance3D:
	var piece: MeshInstance3D = _world._add(_shape.mesh(true),label,_cloth)
	piece.reparent(root,false)
	_shape = Batch.new()
	return piece

func _jacket() -> void:
	_drape([
		[.708,.169,.138,.0,.003,.061],[.733,.193,.147,.0,.003,.037],
		[.781,.192,.137,.0,.003,.057],[.858,.168,.134,.0,.0,.063],
		[.896,.147,.126,.0,.0,.029],[.971,.148,.122,.0,.0,.052],
		[1.016,.165,.131,.0,.0,.086],[1.042,.159,.123,.0,.0,.043],
		[1.117,.172,.139,.0,.013,.027],[1.187,.178,.145,.0,.019,.032],
		[1.228,.184,.136,.0,.019,.046],[1.301,.199,.129,.0,.017,.022],
		[1.339,.209,.108,.0,.02,.027],[1.376,.139,.112,.0,.02,.027],
		[1.391,.029,.052,.0,.02,.014],
	],PVC)
	_drape([[.898,.159,.134,.0,.0,.017],[.962,.157,.138,.0,.0,.027]],BELT)
	_drape([[1.204,.19,.153,.0,.019,.021],[1.259,.204,.148,.0,.019,.018]],STRIPE)
	_drape([[1.328,.132,.142,.0,-.008,.053],[1.376,.145,.151,.0,-.009,.041],
		[1.413,.117,.108,.0,.011,.021],[1.411,.067,.077,.0,.019,.01]],YOKE)
	_shape.rod(Vector3(.0,1.327,.022),Vector3(.0,1.517,.031),.072,DUCK,12)
	for s: float in [-1.,1.]:
		_shape.box(Vector3(s*.098,.834,.127),Vector3(.086,.123,.054),BELT)
		_shape.box(Vector3(s*.087,.867,.161),Vector3(.048,.026,.023),BUCKLE)
		_shape.bar(Vector3(.086*s,1.32,-.09),Vector3(-.126*s,.954,-.101),.043,DUCK,.035)
		_fold(Vector3(.155*s,.856,-.074),Vector3(.074,.112,.072),BELT)
	_shape.box(Vector3(.0,.927,.142),Vector3(.073,.058,.022),BUCKLE)
	_shape.bar(Vector3(.0,1.364,.136),Vector3(.0,1.164,.171),.026,DUCK)
	_shape.bar(Vector3(.0,1.164,.171),Vector3(.0,.918,.137),.026,DUCK)
	_shape.box(Vector3(.087,1.132,.151),Vector3(.103,.119,.031),YOKE)
	_shape.box(Vector3(.091,1.173,.173),Vector3(.111,.044,.012),BELT)
	_shape.box(Vector3(.091,1.174,.182),Vector3(.041,.018,.008),BUCKLE)
	_shape.bar(Vector3(.117,1.19,-.081),Vector3(.023,.946,-.125),.039,DUCK)
	for i in 4:
		var a := Vector3(.163,1.017+i*.034,-.034+.016*sin(i))
		var b := a+Vector3(-.044,.011,-.069)
		_shape.bar(a,b,.019,PVC)

	# Rolled hood and an insulated test set on the right hip.
	_fold(Vector3(.0,1.312,-.109),Vector3(.16,.071,.047),PVC)
	_shape.box(Vector3(.178,.946,-.08),Vector3(.077,.184,.069),RUBBER)
	_shape.rod(Vector3(.18,.983,-.084),Vector3(.21,1.171,-.084),.009,RUBBER)

func _helmet() -> void:
	# Hair covers the nape, the brim shades the eyes.
	_fold(Vector3(.0,1.541,.042),Vector3(.097,.139,.112),SKIN)
	_fold(Vector3(.0,1.552,-.004),Vector3(.115,.13,.109),HAIR)
	_fold(Vector3(.0,1.459,-.066),Vector3(.081,.099,.058),HAIR)
	_fold(Vector3(.0,1.505,.135),Vector3(.046,.051,.026),SKIN)
	_shape.rod(Vector3(.0,1.546,.139),Vector3(.0,1.515,.171),.014,SKIN,8,.022)
	for s: float in [-1.,1.]:
		_fold(Vector3(.098*s,1.515,.019),Vector3(.023,.041,.033),SKIN)
		_shape.bar(Vector3(.036*s,1.555,.152),Vector3(.095*s,1.559,.123),.016,HAIR)
		_shape.bar(Vector3(.046*s,1.54,.152),Vector3(.078*s,1.54,.128),.012,HAIR)
	_fold(Vector3(.0,1.372,-.148),Vector3(.046,.098,.039),HAIR)
	for i in 7:
		var x := .009*i-.027
		var h := .021*sin(float(i)*3.57)
		var lock := Vector3(x,1.363,-.174)
		_shape.rod(lock,Vector3(x+.013,1.288+h,-.172),.013,HAIR,7,.004)

	_shape.rod(Vector3(.0,1.417,-.14),Vector3(.0,1.437,-.134),.041,RUBBER,12)
	_drape([
		[1.586,.144,.182,.0,.066,.009],[1.603,.146,.186,.0,.066,.005],
		[1.608,.137,.148,.0,.042,.004],[1.651,.129,.144,.0,.041,.005],
		[1.689,.108,.119,.0,.041,.007],[1.719,.064,.072,.0,.041,.006],
		[1.726,.002,.003,.0,.041,.0],
	],HARD_HAT)
	_drape([[1.617,.139,.15,.0,.044,.002],[1.639,.135,.149,.0,.044,.002]],BELT)
	_shape.bar(Vector3(.0,1.724,-.037),Vector3(.0,1.724,.113),.034,HARD_HAT)

func _leg(s: float) -> void:
	var ankle := Vector3(.104*s,.119,-.037*s)
	var knee := Vector3(.092*s,.477,.029)
	_tube(ankle,knee,.079,.088,DUCK)
	_tube(knee,Vector3(.093*s,.823,.0),.089,.099,DUCK)
	_shape.rod(ankle,ankle+Vector3.UP*.269,.083,RUBBER,11,.091)
	_shape.rod(ankle+Vector3.UP*.221,ankle+Vector3.UP*.256,.094,STRIPE,11)
	_fold(ankle+Vector3(.0,-.044,.048),Vector3(.089,.084,.169),RUBBER)
	_shape.box(ankle+Vector3(.0,-.094,.043),Vector3(.151,.042,.296),RUBBER)

func _sleeve() -> void:
	_fold(Vector3.ZERO,Vector3(.082,.077,.08),YOKE)
	_tube(Vector3.UP*.014,Vector3.DOWN*.29,.083,.069,PVC)
	_shape.rod(Vector3.DOWN*.101,Vector3.DOWN*.151,.087,STRIPE,12,.082)
	_fold(Vector3.DOWN*.29,Vector3(.073,.07,.071),PVC)

func _glove() -> void:
	_tube(Vector3.ZERO,Vector3.DOWN*.23,.071,.053,PVC)
	_shape.rod(Vector3.DOWN*.193,Vector3.DOWN*.244,.058,DUCK,11)
	_shape.rod(Vector3.DOWN*.227,Vector3.DOWN*.278,.044,GLOVE,11)
	_fold(Vector3.DOWN*.29,Vector3(.049,.063,.057),GLOVE)
	for i in 4:
		var p := Vector3(.04,-.295,.034-i*.022)
		_shape.rod(p,p+Vector3(-.036,-.044,.0),.013,GLOVE,6,.01)

func _segment(piece: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var axis := a-b
	var y := axis.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z)<.93 else Vector3.RIGHT).normalized()
	piece.transform = Transform3D(Basis(x,axis/.29,x.cross(y)),a)

func _arm(i: int, shoulder: Vector3, target: Vector3, side: float) -> void:
	# Equal-length links. Bend toward the outside of the coat to keep both
	# hands planted on the receiver without changing the length of an arm.
	var axis := (target-shoulder).normalized()
	var reach := minf(shoulder.distance_to(target),.576)
	var pole := Vector3(side*.47,-1.,.51)
	if target.y<1.15:
		pole = pole.lerp(Vector3(side*.12,-.21,-1.),smoothstep(.0,.29,1.15-target.y))
	var bend := (pole-axis*axis.dot(pole)).normalized()
	var elbow := shoulder+axis*reach*.5+bend*sqrt(.29*.29-.25*reach*reach)
	_segment(upper[i],shoulder,elbow)
	_segment(lower[i],elbow,shoulder+axis*reach)

func pose(frame: Transform3D, hook: Vector3, time: float, seconds: float) -> Transform3D:
	var release := smoothstep(2.82,6.18,seconds)
	var hands := smoothstep(6.12,8.3,seconds)
	var turn := smoothstep(7.1,10.33,seconds)
	var stoop := smoothstep(9.75,12.22,seconds)
	var step := smoothstep(11.68,12.66,seconds)
	var right := smoothstep(11.02,13.61,seconds)
	var walk := smoothstep(9.7,10.69,seconds)
	var phase := maxf(seconds-9.7,.0)*5.76
	var retreat := maxf(seconds-12.42,.0)*.935
	var breath := sin(time*1.68)*.008
	var lift := breath+.019*walk*absf(sin(phase))
	var pivot := Vector3(.152,-.223,.667).lerp(Vector3(.051,-.223,.534),release)
	pivot.z += stoop*1.337
	pivot.x += retreat
	pivot.y -= step*.387
	var yaw := lerpf(-2.05,-2.777,release)
	yaw = lerpf(yaw,.172,turn)+right*1.554+.09*sin(phase)*walk
	var actor := Transform3D(Basis(Vector3.UP,yaw),pivot)
	root.transform = frame*actor
	var torso := Basis(Vector3.RIGHT,.133*turn)
	var pivot_hip := Vector3.UP*.834
	body.transform = Transform3D(torso,pivot_hip-torso*pivot_hip+Vector3.UP*lift)
	var neck := Vector3(.0,1.382,.048)
	var check_exit := smoothstep(9.18,10.77,seconds)*(1.-right)
	var glance := Basis(Vector3.UP,.212*smoothstep(.1,2.64,seconds)-.184*release+.82*check_exit)
	glance *= Basis(Vector3.RIGHT,.103+breath*1.52+.223*turn)
	head.transform = body.transform*Transform3D(glance,neck-glance*neck)
	var axis := Vector3(.0,.738,-.674).normalized()
	var x := axis.cross(Vector3.RIGHT)
	var grip := actor*head.transform*Transform3D(Basis(x,axis,x.cross(axis)),GRIP)
	var phone := grip.interpolate_with(Transform3D(Basis.IDENTITY,hook),release)
	var in_arm := actor.affine_inverse()*phone
	for i in 2:
		var side := 2.*i-1.
		var joint := body.transform * Vector3(side*.181,1.314,.021)
		var handle := in_arm * Vector3(.0,side*.044,.024)
		var swing := side*sin(phase)*walk
		var idle := Vector3(side*.214,.766+lift,.079-swing*.213)
		_arm(i,joint,handle.lerp(idle,hands),side)
		var hip := Vector3(.0,.796,.0)
		var lean := -.362*swing
		var brace := .249*smoothstep(.13,1.45,seconds)*(1.-turn) if i==1 else .0
		var step_frame := Basis(Vector3.RIGHT,lean+brace)
		legs[i].transform = Transform3D(step_frame,hip-step_frame*hip)
	return phone
