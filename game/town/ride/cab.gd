extends Node3D
## The county pickup, seen from behind its wheel. Local to the truck: it looks
## along -z, stands on y 0, and its middle is the middle of the lane. The model
## comes out of tools/town/ride/cab.py, which works in the same axes, so every
## part that moves is turned round a point given here.

const EYE := Vector3(-.40,1.56,.12)
const WHEEL := Vector3(-.40,1.150,-.300)
const TILT := .62
const DIALS := Vector3(-.655,1.092,-.572)
const CLOCK := Vector3(.055,1.196,-.549)
const FOOT := Vector2(1.283,-.930)		# Windshield, y and z
const HEAD := Vector2(1.905,-.395)
const WIPERS := [-.66,.02]
const STROKE := 1.72
const PERIOD := 1.5
const GAUGES := {"Fuel":[Vector2(.075,.092),.30],"Temp":[Vector2(.075,.026),-.12],"Oil":[Vector2(.435,.092),.10],"Volts":[Vector2(.435,.026),-.05]}

var lamp: SpotLight3D
var riders := {}		# id -> the shape under the blanket
var dome := 0.			# The lamp in the roof, 0 to 1
var dials := 1.
var behind := 0.		# A pair of lamps in the mirror
var passing := Vector4.ZERO
var passing_colour := Vector3.ONE
var _parts := {}
var _finish: ShaderMaterial
var _panes: Array[ShaderMaterial] = []
var _mirrors: Array[ShaderMaterial] = []
var _shower: ShaderMaterial
var _signals: Array[Node3D] = []
var _radio: StandardMaterial3D
var strokes := 0		# Wiper strokes and ticks of the signal so far, for the sounds
var ticks := 0
var _beat := 0.
var _blink := 0.
var _turn := 0.
var _dial := 0.
var _way := 0.
var _gone := Vector3.ZERO
var _breath := 0.

func make(place) -> void:
	var model: Node3D = preload("res://town/ride/cab/cab.glb").instantiate()
	add_child(model)
	_finish = ShaderMaterial.new(); _finish.shader = preload("res://town/ride/cab/cab.gdshader")
	_finish.set_shader_parameter("sheet",preload("res://town/ride/cab/cab_sheet.png"))
	_finish.set_shader_parameter("relief",preload("res://town/ride/cab/cab_relief.png"))
	for part in model.get_children():
		_parts[String(part.name)] = part
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = _finish
	for who in ["Rider","Second","Child"]: _parts[who].visible = false
	_glass(); _mirror(); _rain()
	# Arrows and the one small lamp of the county's set.
	for side: float in [-1.,1.]:
		var arrow: MeshInstance3D = place._ball(self,DIALS+Vector3(.255+side*.052,.134,.004),Vector3(.009,.006,.003),"online")
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_signals.append(arrow)
	var bead: MeshInstance3D = place._ball(self,Vector3(.172,.985,-.389),Vector3(.007,.007,.004),"amber")
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_radio = StandardMaterial3D.new(); _radio.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _radio.albedo_color = Color(1.,.50,.12)
	bead.material_override = _radio
	lamp = SpotLight3D.new(); add_child(lamp)
	lamp.position = Vector3(-.66,.80,-2.60); lamp.rotation.x = -.055
	lamp.light_color = Color("ffe2b4"); lamp.light_energy = 26.; lamp.spot_range = 70.; lamp.spot_angle = 27.; lamp.spot_angle_attenuation = .7
	lamp.spot_attenuation = .9; lamp.shadow_enabled = true; lamp.light_cull_mask = place.LAYER; lamp.shadow_bias = .06
	place._soft(self,Vector3(-.80,1.09,-.30),Vector3(.12,.16,.26),"door")

# Glass. ----------------------------------------------------------------------

## A point on the windshield: metres from the middle, metres up along the glass.
static func screen(x: float, up: float) -> Vector3:
	var long := (HEAD-FOOT).length()
	var p := FOOT.lerp(HEAD,up/long)
	return Vector3(x,p.x,p.y+.055*(x/.8)*(x/.8))

func _pane(points: Callable, columns: int, rows: int) -> ShaderMaterial:
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows+1:
		for i in columns+1:
			var got: Array = points.call(float(i)/columns,float(j)/rows)
			tool.set_uv(got[1]); tool.add_vertex(got[0])
	for j in rows:
		for i in columns:
			var a := j*(columns+1)+i
			for k in [a,a+1,a+columns+1,a+1,a+columns+2,a+columns+1]: tool.add_index(k)
	tool.generate_normals()
	var node := MeshInstance3D.new(); node.mesh = tool.commit(); add_child(node)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = preload("res://town/ride/cab/pane.gdshader"); m.render_priority = 20
	node.material_override = m
	_panes.append(m)
	return m

func _glass() -> void:
	var long := (HEAD-FOOT).length()
	var front := _pane(func(u: float, v: float) -> Array:
		var x := lerpf(-1.,1.,u)*lerpf(.835,.735,v)
		return [screen(x,v*long),Vector2(x,v*long)],14,6)
	front.set_shader_parameter("wiped",true)
	front.set_shader_parameter("period",PERIOD)
	var low := (1.262-FOOT.x)/(HEAD.x-FOOT.x)*long
	front.set_shader_parameter("foot_a",Vector2(WIPERS[0],low)); front.set_shader_parameter("foot_b",Vector2(WIPERS[1],low))
	for side: float in [-1.,1.]:
		_pane(func(u: float, v: float) -> Array:
			var z := lerpf(lerpf(-.88,-.40,v),.44,u)
			return [Vector3(side*lerpf(.852,.750,v),lerpf(1.285,1.905,v),z),Vector2(z,v*.62)],6,4)
	_pane(func(u: float, v: float) -> Array:
		var x := lerpf(-.69,.69,u)*lerpf(1.,.955,v)
		return [Vector3(x,lerpf(1.325,1.802,v),lerpf(.634,.588,v)),Vector2(x,v*.48)],6,3)

func _mirror() -> void:
	for each in [[Vector3(0.,1.798,-.352),.05,-.12,Vector2(.234,.050),.0118,Vector2(1.5,.32)],
			[Vector3(-1.055,1.415,-.575),0.,.22,Vector2(.142,.200),.0308,Vector2(.80,1.12)],[Vector3(1.055,1.415,-.575),0.,-.22,Vector2(.142,.200),.0308,Vector2(.80,1.12)]]:
		var quad := QuadMesh.new(); quad.size = each[3]
		var node := MeshInstance3D.new(); node.mesh = quad; add_child(node)
		node.basis = Basis(Vector3.UP,each[2])*Basis(Vector3.RIGHT,each[1])
		node.position = each[0]+node.basis.z*each[4]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new(); m.shader = preload("res://town/ride/cab/mirror.gdshader")
		m.set_shader_parameter("glass",each[5])
		node.material_override = m
		_mirrors.append(m)

func _rain() -> void:
	var random := RandomNumberGenerator.new(); random.seed = 1004
	var quad := QuadMesh.new(); quad.size = Vector2(2,2)
	var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.use_custom_data = true; many.mesh = quad; many.instance_count = 1300
	for i in many.instance_count:
		many.set_instance_transform(i,Transform3D.IDENTITY)
		many.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	var node := MultiMeshInstance3D.new(); node.multimesh = many; add_child(node)
	node.custom_aabb = AABB(Vector3(-6,-1,-22),Vector3(12,8,22))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shower = ShaderMaterial.new(); _shower.shader = preload("res://town/ride/cab/shower.gdshader")
	node.material_override = _shower

# People. ---------------------------------------------------------------------

## A shape under a gray blanket, face to the window.
func seat(_place, who: String, index: int) -> void:
	if riders.has(who): return
	var shape: Node3D = _parts["Second" if index>0 else ("Child" if who=="owen" else "Rider")]
	shape.visible = true
	riders[who] = shape

# Every frame. ----------------------------------------------------------------

## Turn a part round a point of the truck.
func _spin(part: String, at: Vector3, axis: Vector3, angle: float) -> void:
	var turn := Basis(axis,angle)
	_parts[part].transform = Transform3D(turn,at-turn*at)

func hour(minutes: float) -> void:
	_spin("Hour",CLOCK,Vector3.BACK,-TAU*fposmod(minutes,720.)/720.)
	_spin("Minute",CLOCK,Vector3.BACK,-TAU*fposmod(minutes,60.)/60.)

func frame(dt: float, speed: float, turn: float, blink: float, _wet: float) -> void:
	var body := global_transform
	_turn = lerpf(_turn,turn,1.-exp(-dt*7.))
	_spin("Wheel",WHEEL,Basis(Vector3.RIGHT,-TILT)*Vector3.BACK,_turn)
	_dial = lerpf(_dial,clampf(absf(speed)*2.237,0.,85.),1.-exp(-dt*4.))
	var shiver := .012*sin(Time.get_ticks_msec()*.041)*clampf(absf(speed)*.2,.2,1.)
	_spin("Speed",DIALS+Vector3(.255,.062,0.),Vector3.BACK,-lerpf(-1.42,1.42,_dial/85.)+shiver)
	for id in GAUGES:
		var g: Array = GAUGES[id]
		_spin(id,DIALS+Vector3(g[0].x,g[0].y,0.),Vector3.BACK,-g[1]*2.-.3*shiver)
	# Wipers: up and back, a little slower on the way down.
	_beat += dt/PERIOD
	if _beat>=1.: strokes += 1
	_beat = fposmod(_beat,1.)
	var up := .5-.5*cos(_beat*TAU)
	var out := Vector3(0.,-(HEAD.y-FOOT.y),HEAD.x-FOOT.x).normalized()
	for i in 2: _spin("WiperL" if i==0 else "WiperR",screen(WIPERS[i],0.)+Vector3(0.,1.262-FOOT.x,0.),out,up*STROKE)
	var was := int(_blink/.72) if _blink>0. else -1
	_blink = _blink+dt if blink!=0. else 0.
	if blink!=0. and int(_blink/.72)!=was: ticks += 1
	for i in 2: _signals[i].visible = blink==float(i*2-1) and fmod(_blink,.72)<.4
	_way += speed*dt
	_gone += Vector3(0.,0.,-speed*dt)
	_finish.set_shader_parameter("body",body)
	_finish.set_shader_parameter("dials",dials)
	_finish.set_shader_parameter("dome",dome)
	_finish.set_shader_parameter("passing",passing)
	_finish.set_shader_parameter("passing_colour",passing_colour)
	var glare := passing_colour*clampf(passing.w/maxf(4.,Vector3(passing.x,passing.y,passing.z).length_squared()),0.,.5)
	for pane in _panes:
		pane.set_shader_parameter("beat",_beat)
		pane.set_shader_parameter("wind",speed)
		pane.set_shader_parameter("glare",glare)
	# Whoever leans at the window breathes on it.
	_breath += dt
	_panes[2].set_shader_parameter("breath",Vector2(.10,.33))
	_panes[2].set_shader_parameter("fog",0. if riders.is_empty() else .55+.25*sin(_breath*1.35))
	for m in _mirrors:
		m.set_shader_parameter("way",_way); m.set_shader_parameter("behind",behind); m.set_shader_parameter("turn",clampf(turn*.1,-.4,.4))
	_shower.set_shader_parameter("body",body); _shower.set_shader_parameter("gone",_gone); _shower.set_shader_parameter("pace",Vector3(0.,0.,-speed))
