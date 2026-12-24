extends RefCounted
## The west lot on the old pair. A coin telephone in an aluminium box with a glass
## door, hinge on the left as seen from the dispatch window. Coordinates below
## are local to the booth, with +Z toward the station. The model, its sheets and
## the light of its tube come out of tools/storm/box_0188.py.

const Batch = preload("res://storm/batch.gd")
const HINGE := Vector3(-.488,.0,1.052)
const BEACON := Vector3(.0,2.023,.809)
const CANOPY := Vector3(.0,1.526,.923)
const HOOK := Vector3(-.129,.913,.219)
const FOOT := Vector3(-.150,.572,.134)
const PAD := -.223
const PANE := Vector2(.862,1.262)
# As high as a mouth, between the handset and whoever looks from the station, and
# beside the pale notice, so that the two are not taken for one thing.
const MOUTH := Vector2(-.052,.288)
# Half the width of the patch, from one look to the next.
const LOOKS := [.104,.091,.117,.098,.110,.087,.114]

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
var _world
var _dangling := false
var _pieces := {}
var _shell: ShaderMaterial
var _leaf: ShaderMaterial
var _loose: ShaderMaterial
var _fogged: ShaderMaterial	# The pane in the door.
var _looks := 0
var _sides: ShaderMaterial
var _breath := true
var _below := {}	# What the flood shows of the parts that move.

func build(world, basis: Transform3D) -> void:
	_world = world
	frame = basis
	var box := preload("res://storm/box_0188.glb").instantiate()
	for piece in box.get_children():
		_pieces[str(piece.name)] = piece.mesh
	box.free()
	_shell = _finish()
	_leaf = _finish()
	_loose = _finish()
	_loose.set_shader_parameter("loose",true)
	world._mirror(_part("Shell","Valley public telephone",_shell))
	door = _part("Door","Pull to open",_leaf)
	handset = _part("Handset","West lot receiver",_loose)
	for piece: MeshInstance3D in [door,handset]:
		_below[piece] = world._mirror(piece)
	_glaze()
	_flex()
	_receiver(Transform3D(Basis.IDENTITY,HOOK))
	_open(.0)

func _finish() -> ShaderMaterial:
	var mat: ShaderMaterial = _world._weather("box_shell",true)
	mat.set_shader_parameter("sheet",preload("res://storm/box_sheet.png"))
	mat.set_shader_parameter("relief",preload("res://storm/box_relief.png"))
	mat.set_shader_parameter("light",preload("res://storm/box_light.png"))
	mat.set_shader_parameter("drops",preload("res://storm/car_rain.png"))
	return mat

func _part(piece: String, label: String, material: Material) -> MeshInstance3D:
	var obj: MeshInstance3D = _world._add(_pieces[piece],label,material)
	obj.transform = frame
	return obj

func _glaze() -> void:
	# The flood breaks its picture up too far to show the panes, so they have no twin.
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://storm/booth.gdshader")
	glass.render_priority = -3
	glass.set_shader_parameter("pane",preload("res://storm/box_pane.png"))
	glass.set_shader_parameter("drops",preload("res://storm/car_rain.png"))
	var pane := QuadMesh.new()
	pane.size = PANE
	_sides = glass
	_fogged = glass.duplicate()
	var window: MeshInstance3D = _world._add(pane,"Tempered glass",_fogged)
	window.reparent(door,false)
	window.position = Vector3(.488,.845,.0)
	var view := VisibleOnScreenNotifier3D.new()
	view.layers = window.layers
	view.aabb = AABB(Vector3(-PANE.x*.5,-PANE.y*.5,-.02),Vector3(PANE.x,PANE.y,.04))
	window.add_child(view)
	view.screen_entered.connect(_look)
	_breathe()
	for s: float in [-1.,1.]:
		var bays := Batch.new()
		var x := s*.5325
		for bay in 2:
			var a := Vector3(x,1.489,-.188+bay*.6295)
			var b := a+Vector3.BACK*.5895
			var from := .02+.32*bay+(.0 if s<.0 else .11)
			bays.quad(a if s<.0 else b,b if s<.0 else a,(b if s<.0 else a)-Vector3.UP*1.276,
				(a if s<.0 else b)-Vector3.UP*1.276,Color.WHITE,from,from+.68)
		var side: MeshInstance3D = _world._add(bays.mesh(),"Side panes",glass)
		side.transform = frame

func _look() -> void:
	_looks += 1
	_breathe()

## Somebody has just breathed on the inside of the door. Nobody is in there, and
## whoever looks again finds the patch a little larger or smaller.
func _breathe() -> void:
	var mouth := Vector4.ZERO
	if _breath:
		var at := MOUTH+Vector2(sin(_looks*2.4),cos(_looks*1.7))*.011
		mouth = Vector4(at.x,at.y,LOOKS[_looks%LOOKS.size()],1.)
	_fogged.set_shader_parameter("mouth",mouth)

## The glass is clear from the moment a call from this box has been answered and
## nobody was in it, and as long as somebody stands there for all to see.
func _known(context: Dictionary) -> bool:
	return context.get("seen",{}).has("heard_booth") or "booth" in context.get("active",[]) or context.get("results",{}).has("booth")

func _flex() -> void:
	var cable := Batch.new()
	for i in 22:
		cable.rod(Vector3.UP*i/22.,Vector3.UP*(i+1)/22.,.0085,Color.WHITE,7)
	_cord.shader = preload("res://storm/armored.gdshader")
	line = _world._add(cable.mesh(),"Armored flex",_cord)
	line.transform = frame
	line.extra_cull_margin = 2.
	_world._mirror(line)

func _move(piece: MeshInstance3D, pose: Transform3D) -> void:
	piece.transform = pose
	var twin: MeshInstance3D = _below[piece]
	twin.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*pose.basis,
		Vector3(pose.origin.x,2.*_world._water_level-pose.origin.y,pose.origin.z))
	_world._twins[twin] = pose.origin.y

func _receiver(pose: Transform3D) -> void:
	_move(handset,frame*pose)
	var p := pose*(Vector3.DOWN*.137)
	_cord.set_shader_parameter("end",p)
	_cord.set_shader_parameter("sag",clampf(.369-.274*p.distance_to(FOOT),.089,.296))

## The amber lamp on the roof.
func shine(value: float) -> void:
	for mat in [_shell,_leaf]:
		mat.set_shader_parameter("ringing",value)

func _restore() -> void:
	if not _hooked:
		_hooked = true
		_receiver(Transform3D(Basis.IDENTITY,HOOK))

func _lost_ring() -> void:
	# Lyle asks the dispatcher for a little silver ring from the sill.
	ring = _part("Ring","Silver band",_loose)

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
	if _breath==_known(context):
		_breath = not _breath
		_breathe()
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

## By the hand of somebody who stands at the box. At is where the receiver is,
## in the axes of the box, or null for its hook.
func pose(ajar: float, at: Variant = null, steam := 0.) -> void:
	_open(ajar)
	for mat in [_fogged,_sides]: mat.set_shader_parameter("steam",steam)
	if at is Transform3D:
		_hooked = false
		_receiver(at)
	else: _restore()

func _open(amount: float) -> void:
	if is_equal_approx(amount,_amount):
		return
	_amount = amount
	_move(door,frame*Transform3D(Basis(Vector3.UP,-1.514*amount),HINGE))
	_leaf.set_shader_parameter("ajar",smoothstep(.0,.08,amount))
