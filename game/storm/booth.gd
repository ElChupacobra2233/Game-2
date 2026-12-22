extends RefCounted
## The west lot on the old pair. A little coin phone with a glass door,
## hinge on the left as seen from the dispatch window. Coordinates below
## are local to the booth, with +Z toward the station.

const Batch = preload("res://storm/batch.gd")
const FRAME := Color("99a19d")
const BLUE := Color("214f6b")
const SEAL := Color("1d272b")
const FLOOR := Color("545957")
const LAMP := Color("dcf3e6")
const HINGE := Vector3(-.488,.0,1.052)
const BEACON := Vector3(.0,2.023,.809)
const CANOPY := Vector3(.0,1.526,.923)
const HOOK := Vector3(-.129,.913,.219)
const PAD := -.223

var frame: Transform3D
var door: MeshInstance3D
var handset: MeshInstance3D
var line: MeshInstance3D
var _amount := -1.
var mari
var ring: MeshInstance3D
var has_wake := false
var _cord := ShaderMaterial.new()
var _hooked := true
const STAMP := 8520.
var _metal: Material
var _world
var _dangling := false

func build(world, basis: Transform3D, body: Batch, mirror: Batch, surface: Material) -> void:
	_world = world
	frame = basis
	_metal = surface
	body.box(Vector3(.0,-.406,.429),Vector3(1.229,.301,1.509),FLOOR)
	body.box(Vector3(.0,PAD-.031,.422),Vector3(1.123,.062,1.399),FRAME)
	body.box(Vector3(.0,.726,-.237),Vector3(1.129,1.947,.054),BLUE)
	body.box(Vector3(.0,.716,-.199),Vector3(1.049,1.826,.031),FLOOR)
	body.box(Vector3(.0,1.859,.417),Vector3(1.177,.079,1.421),FRAME)
	body.box(Vector3(.0,1.707,.416),Vector3(1.117,.298,1.365),BLUE)
	body.box(Vector3(.0,1.543,.816),Vector3(.788,.031,.247),LAMP)
	body.box(Vector3(.0,1.71,1.116),Vector3(.875,.253,.041),SEAL)
	mirror.box(Vector3(.0,.764,-.121),Vector3(1.06,2.208,.191),BLUE)
	mirror.box(Vector3(.0,1.724,.471),Vector3(1.107,.308,1.31),BLUE)
	mirror.box(Vector3(.0,-.36,.486),Vector3(1.17,.311,1.353),FLOOR)
	for side in [-1.,1.]:
		var x: float = .519*side
		for z in [-.213,.403,1.056]:
			body.box(Vector3(x,.692,z),Vector3(.081,1.924,.066),FRAME)
			body.box(Vector3(x,.694,z+.039),Vector3(.044,1.819,.026),SEAL)
		body.box(Vector3(x,-.01,.41),Vector3(.055,.39,1.24),BLUE)
		body.box(Vector3(x,.634,.41),Vector3(.062,.051,1.243),FRAME)
		body.box(Vector3(x,.689,.41),Vector3(.052,.033,1.211),SEAL)
		mirror.box(Vector3(x,.703,1.058),Vector3(.074,1.861,.099),FRAME)
	for i in 13:
		body.box(Vector3(-.439+i*.073,1.509,-.152),Vector3(.036,.061,.037),SEAL)
	for y in [.163,.895,1.432]:
		var axis := HINGE+Vector3(.0,y,.055)
		body.rod(axis-Vector3.UP*.064,axis+Vector3.UP*.064,.025,FRAME,10)
	body.rod(BEACON-Vector3.UP*.133,BEACON-Vector3.UP*.054,.104,SEAL,14)
	body.rod(BEACON+Vector3.UP*.056,BEACON+Vector3.UP*.079,.083,FRAME,14)
	_build_door(world)
	_build_handset(world)
	_open(.0)

func _build_door(world) -> void:
	var leaf := Batch.new()
	for y in [-.103,1.509]:
		leaf.box(Vector3(.477,y,.0),Vector3(.947,.077,.044),FRAME)
	for x in [.041,.916]:
		leaf.box(Vector3(x,.694,.0),Vector3(.064,1.747,.06),FRAME)
		leaf.box(Vector3(x,.682,.033),Vector3(.032,1.674,.013),SEAL)
	leaf.box(Vector3(.472,.064,.0),Vector3(.836,.257,.059),BLUE)
	leaf.box(Vector3(.475,.211,.0),Vector3(.901,.039,.064),FRAME)
	leaf.box(Vector3(.475,.246,.0),Vector3(.871,.019,.036),SEAL)
	for h in [.583,.934]:
		leaf.rod(Vector3(.909,h,.022),Vector3(.867,h,.1),.012,FRAME)
	leaf.rod(Vector3(.867,.559,.1),Vector3(.867,.956,.1),.019,FRAME,9)
	leaf.rod(Vector3(.867,.617,.1),Vector3(.867,.898,.1),.021,SEAL,9)
	door = world._add(leaf.mesh(),"Pull to open",_metal)
	var pane := QuadMesh.new()
	pane.size = Vector2(.866,1.343)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://storm/booth.gdshader")
	glass.render_priority = -3
	glass.set_shader_parameter("rain",world.GLASS)
	var window: MeshInstance3D = world._add(pane,"Tempered glass",glass)
	window.reparent(door,false)
	window.position = Vector3(.471,.821,.0)

func _build_handset(world) -> void:
	var receiver := Batch.new()
	for s in [-1.,1.]:
		var p := Vector3(.0,.137*s,.008)
		receiver.rod(p-Vector3.BACK*.076,p,.053,SEAL,14,.042)
		receiver.rod(p-Vector3.BACK*.081,p-Vector3.BACK*.057,.054,SEAL,14)
	receiver.rod(Vector3(.0,-.147,.0),Vector3(.0,.147,.0),.026,SEAL,10)
	handset = world._add(receiver.mesh(),"West lot receiver",_metal)
	handset.transform = frame*Transform3D(Basis.IDENTITY,HOOK)
	var cable := Batch.new()
	for i in 18:
		cable.rod(Vector3.UP*i/18.,Vector3.UP*(i+1)/18.,.01,SEAL,7)
	_cord.shader = preload("res://storm/armored.gdshader")
	line = world._add(cable.mesh(),"Armored flex",_cord)
	line.transform = frame
	line.extra_cull_margin = 2.
	_receiver(Transform3D(Basis.IDENTITY,HOOK))

func _receiver(pose: Transform3D) -> void:
	handset.transform = frame*pose
	var p := pose*(Vector3.DOWN*.137)
	_cord.set_shader_parameter("end",p)
	_cord.set_shader_parameter("sag",clampf(.369-.274*p.distance_to(Vector3(-.223,.589,.154)),.089,.296))

func _restore() -> void:
	if not _hooked:
		_hooked = true
		_receiver(Transform3D(Basis.IDENTITY,HOOK))

func _lost_ring() -> void:
	# Lyle asks the dispatcher for a little silver ring from the sill.
	var band := Batch.new()
	var center := Vector3(.236,.442,.211)
	var prev := center+Vector3.RIGHT*.012
	for i in range(1,15):
		var angle := i*TAU/14.
		var next := center+Vector3(cos(angle),.09*sin(angle),sin(angle))*.012
		band.rod(prev,next,.003,FRAME,6)
		prev = next
	band.box(center+Vector3(.0,.005,.012),Vector3(.009,.01,.006),LAMP)
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color("e5edfc")
	silver.metallic = .68
	silver.roughness = .168
	silver.emission_enabled = true
	silver.emission = Color("8b9597")
	ring = _world._add(band.mesh(),"Silver band",silver)
	ring.transform = frame

func _wake(active: bool, progress: float) -> void:
	if active:
		var p: Vector3 = mari.root.position
		var strength := smoothstep(10.44,12.,progress)*(1.-smoothstep(17.6,19.94,progress))
		_world._water.set_shader_parameter("wake",Vector4(p.x,p.z,progress,strength))
	elif has_wake:
		_world._water.set_shader_parameter("wake",Vector4.ZERO)
	has_wake = active

## "sway" keeps the pace of the rain when the clock of the shift hurries.
func sync(context: Dictionary, time: float, sway: float) -> void:
	if _hooked and is_zero_approx(_amount) and not context.has("active") and not context.has("results"):
		return
	var result: String = context.get("results",{}).get("booth","")
	var live: bool = "booth" in context.get("active",[])
	var order: Dictionary = context.get("orders",{}).get("booth",{})
	var sleeve: bool = order.get("id","")=="sleeve"
	var escape := .0
	if result=="saved":
		escape = 20. if sleeve else 2.48+maxf(.0,time-STAMP)*1.34
	elif live:
		if sleeve and order.get("eta",INF)<=STAMP:
			escape = clampf(time-float(order.eta)+20.,.0,20.)
		elif order.get("id","")=="cut":
			var patch: Array = context.get("patch",[])
			if patch.size()>5 and patch[5]==6:
				escape = 2.48
	var seen := (live or result=="saved") and escape<20.
	if _dangling and result=="lost" and time>=STAMP+92.:
		return
	_dangling = result=="lost" and time>=STAMP+92.
	if result=="lost" and not ring:
		_lost_ring()
	if ring:
		ring.visible = result=="lost"
	if seen and not mari:
		mari = preload("res://storm/mari.gd").new()
		mari.build(_world)
	if mari:
		mari.root.visible = seen
	if seen:
		_hooked = false
		_receiver(mari.pose(frame,HOOK,sway,escape))
		_open(.264*smoothstep(.17,2.31,escape)+.71*smoothstep(7.31,10.45,escape))
	elif result=="lost":
		# No body. The receiver is just out of reach above the water.
		_hooked = false
		_open(.137)
		var drift := .038*sin(sway*1.54)*(1.-smoothstep(.0,92.,time-STAMP))
		_receiver(Transform3D(Basis(Vector3.BACK,2.76+drift),Vector3(-.217,.231,.432)))
	else:
		_restore()
		_open(.974 if escape>=20. else .0)
	_wake(seen and escape>10.43,escape)

func _open(amount: float) -> void:
	if is_equal_approx(amount,_amount):
		return
	_amount = amount
	door.transform = frame*Transform3D(Basis(Vector3.UP,-1.514*amount),HINGE)
