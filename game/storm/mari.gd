extends RefCounted
## Mari Peck, telephone apprentice. The pose and walk are functions of
## dispatch time so the player can leave, return and reload mid-rescue.
## Local +Z faces forward. All positions given in metres from the boots.
## tools/storm/figures.py has sewn her jacket and hung it on her; here only
## her bones are moved. The brim and the hood keep her face.

const MODEL := preload("res://storm/figure_mari.glb")
const GRIP := Vector3(.187,1.426,.14)
const PALM := Vector3(0.,.0814,-.030)	# What a closed glove holds, from its wrist.
const TRUNK := 0
const HEAD := 1
const UPPER := 2	# The right one, and after it the left one.
const FORE := 4
const HAND := 6
const THIGH := 8
const SHIN := 10

var root := Node3D.new()
var twin: MeshInstance3D
var lower: Array[Node3D] = []
var _world
var _bones: Skeleton3D
var _rest: Array[Transform3D] = []

func build(world) -> void:
	_world = world
	var stock := MODEL.instantiate()
	_bones = stock.find_children("*","Skeleton3D",true,false)[0]
	var figure: MeshInstance3D = stock.find_children("*","MeshInstance3D",true,false)[0]
	var cloth: ShaderMaterial = world._weather("oilcloth",true)
	cloth.set_shader_parameter("relief",preload("res://storm/figure_mari_relief.png"))
	cloth.set_shader_parameter("dye",preload("res://storm/figure_mari_dye.png"))
	root.name = "Mari Peck"
	world._scenery.add_child(root)
	root.add_child(stock)
	# The flood shows her moved by the same bones.
	twin = MeshInstance3D.new()
	twin.name = "Reflection"
	twin.mesh = figure.mesh
	twin.skin = figure.skin
	world._scenery.add_child(twin)
	twin.skeleton = twin.get_path_to(_bones)
	for shown: MeshInstance3D in [figure,twin]:
		shown.material_override = cloth
		shown.layers = 2
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.extra_cull_margin = .4
	root.visibility_changed.connect(func(): twin.visible = root.visible)
	for i in range(1,_bones.get_bone_count()): _rest.append(_bones.get_bone_rest(i))
	for i in 2:
		var arm := Node3D.new()
		arm.name = "Cuff"
		root.add_child(arm)
		lower.append(arm)

func _place(bone: int, place: Transform3D) -> void:
	_bones.set_bone_pose(bone+1,place)	# The first one carries the others.

func _limb(a: Vector3, b: Vector3, x: Vector3) -> Transform3D:
	var y := (a-b).normalized()
	return Transform3D(Basis(x,y,x.cross(y)),a)

func _arm(i: int, shoulder: Vector3, hand: Transform3D, side: float) -> void:
	# The elbow goes to the outside of the coat, so that both hands stay on the
	# receiver without changing the length of an arm.
	var first := _rest[UPPER+i].origin.distance_to(_rest[FORE+i].origin)
	var second := _rest[FORE+i].origin.distance_to(_rest[HAND+i].origin)
	var way := hand.origin-shoulder
	var reach := clampf(way.length(),.12,(first+second)*.993)
	var axis := way.normalized()
	var pole := Vector3(side*.47,-1.,.51)
	if hand.origin.y<1.15:
		pole = pole.lerp(Vector3(side*.12,-.21,-1.),smoothstep(.0,.29,1.15-hand.origin.y))
	var along := (first*first-second*second+reach*reach)/(2.*reach)
	var bend := (pole-axis*axis.dot(pole)).normalized()
	var elbow := shoulder+axis*along+bend*sqrt(maxf(0.,first*first-along*along))
	hand.origin = shoulder+axis*reach
	var x := (elbow-shoulder).cross(hand.origin-elbow).normalized()
	_place(UPPER+i,_limb(shoulder,elbow,x))
	lower[i].transform = _limb(elbow,hand.origin,x)
	_place(FORE+i,lower[i].transform)
	_place(HAND+i,hand)

# A glove closed round the receiver. The left one lies on it from outside, the
# right one comes across and holds the end she speaks into.
func _hold(side: float) -> Transform3D:
	var fingers := Vector3(-1.,0.,0.) if side>0. else Vector3(-.35,0.,.94).normalized()
	var back := Vector3(0.,0.,1.) if side>0. else Vector3(-.94,0.,-.35).normalized()
	var turned := Basis(fingers.cross(back),fingers,back)
	return Transform3D(turned,Vector3(0.,side*.044,.024)-turned*PALM)

func _hang(side: float, at: Vector3) -> Transform3D:
	var fingers := Vector3(side*-.05,-1.,.24).normalized()
	var back := Vector3(side,.0,.12)
	back = (back-fingers*back.dot(fingers)).normalized()
	return Transform3D(Basis(fingers.cross(back),fingers,back),at)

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
	# She is bent over the telephone, and later against the water.
	var torso := Basis(Vector3.RIGHT,.095+.075*turn)*Basis(Vector3.BACK,.045*(1.-turn))
	var pivot_hip := Vector3.UP*.834
	var trunk := Transform3D(torso,pivot_hip-torso*pivot_hip+Vector3.UP*lift)
	_place(TRUNK,trunk)
	var neck := Vector3(.0,1.382,.048)
	var check_exit := smoothstep(9.18,10.77,seconds)*(1.-right)
	var glance := Basis(Vector3.UP,.212*smoothstep(.1,2.64,seconds)-.184*release+.82*check_exit)
	glance *= Basis(Vector3.RIGHT,.103+breath*1.52+.223*turn)
	var head := trunk*Transform3D(glance,neck-glance*neck)
	_place(HEAD,head)
	var axis := Vector3(.0,.738,-.674).normalized()
	var x := axis.cross(Vector3.RIGHT)
	var grip := actor*head*Transform3D(Basis(x,axis,x.cross(axis)),GRIP)
	var phone := grip.interpolate_with(Transform3D(Basis.IDENTITY,hook),release)
	var in_arm := actor.affine_inverse()*phone
	for i in 2:
		var side := 2.*i-1.
		var swing := side*sin(phase)*walk
		var hand := in_arm*_hold(side)
		var idle := _hang(side,Vector3(side*.246,.835+lift,.052-swing*.186))
		_arm(i,trunk*_rest[UPPER+i].origin,hand.interpolate_with(idle,hands),side)
		# One knee gives while she stands. In the water both do.
		var ease := (1.-smoothstep(.13,1.45,seconds)) if i==1 else 0.
		var brace := .249*smoothstep(.13,1.45,seconds)*(1.-turn) if i==1 else .0
		var swung := maxf(0.,side*cos(phase))*walk
		var thigh := Basis(Vector3.RIGHT,-.362*swing-.30*swung*swung+brace-.21*ease)
		var hip := _rest[THIGH+i].origin+Vector3.UP*lift*.5
		_place(THIGH+i,Transform3D(thigh,hip))
		var knee := hip+thigh*(_rest[SHIN+i].origin-_rest[THIGH+i].origin)
		_place(SHIN+i,Transform3D(thigh*Basis(Vector3.RIGHT,.34*ease+.06*brace+.72*swung*swung),knee))
	_reflect()
	return phone

func _reflect() -> void:
	var at := root.position
	twin.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*root.basis,Vector3(at.x,2.*_world._water_level-at.y,at.z))
	_world._twins[twin] = at.y
