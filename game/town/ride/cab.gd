extends Node3D
## The county's radio truck, seen from behind its wheel. Local to the truck: it looks
## along -z, stands on y 0, and its middle is the middle of the lane. The model
## comes out of tools/town/ride/cab.py, which works in the same axes, so every
## part that moves is turned round a point given here.

const LAMP := Vector3(-.66,.80,-2.60)	# The one that still burns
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

const People := preload("res://town/people/people.gd")
var riders := {}		# id -> the shape under the blanket
var dome := 0.			# The lamp in the roof, 0 to 1
var dials := 1.
var running := true		# Without the engine the wipers stay where they are
var behind := 0.		# A pair of lamps in the mirror
var passing := Vector4.ZERO
var passing_colour := Vector3.ONE
var _parts := {}
var alone := false		# The seat beside her is empty, and should not be
var _belt: MeshInstance3D
var _finish: ShaderMaterial
var _cloths: Array[ShaderMaterial] = []
var _panes: Array[ShaderMaterial] = []
var _mirrors: Array[ShaderMaterial] = []
var _signals: Array[Node3D] = []
var _radio: StandardMaterial3D
var strokes := 0		# Wiper strokes and ticks of the signal so far, for the sounds
var tops := 0			# and how often they turned back at the top
var ticks := 0
var _beat := 0.
var _blink := 0.
var _turn := 0.
var _dial := 0.
var _way := 0.
var _breath := 0.
var wide: Area3D		# The whole door with its window. It answers only at a stop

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
	_glass(); _mirror()
	# Arrows and the one small lamp of the county's set.
	for side: float in [-1.,1.]:
		var arrow: MeshInstance3D = place._ball(self,DIALS+Vector3(.255+side*.052,.134,.004),Vector3(.017,.011,.004),"online")
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_signals.append(arrow)
	var bead: MeshInstance3D = place._ball(self,Vector3(.172,.985,-.389),Vector3(.007,.007,.004),"amber")
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_radio = StandardMaterial3D.new(); _radio.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _radio.albedo_color = Color(1.,.50,.12)
	bead.material_override = _radio
	place._soft(self,Vector3(-.80,1.09,-.30),Vector3(.12,.16,.26),"door")
	wide = place._soft(self,Vector3(-.80,1.24,-.10),Vector3(.12,1.30,1.10),"door")
	wide.collision_layer = 0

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
	# The hold: a pane on either side and the two doors at the back.
	for side: float in [-1.,1.]:
		_pane(func(u: float, v: float) -> Array:
			var z := lerpf(.50,2.28,u)
			return [Vector3(side*lerpf(.852,.768,v),lerpf(1.302,1.822,v),z),Vector2(z,v*.52)],6,3)
	_pane(func(u: float, v: float) -> Array:
		var x := lerpf(-.80,.80,u)*lerpf(1.,.955,v)
		return [Vector3(x,lerpf(1.302,1.822,v),lerpf(2.345,2.320,v)),Vector2(x,v*.52)],6,3)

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

# People. ---------------------------------------------------------------------

## A shape under a gray blanket, face to the window.
func seat(_place, who: String, index: int) -> void:
	if riders.has(who): return
	var shape: Node3D
	# The first beside her, turned to the window. The second on the folding seat behind.
	if index==0: shape = People.seated(self,who,Vector3(.44,.945,.235),PI,{"on":"bench","mirror":true,"solid":false})
	else: shape = People.seated(self,who,Vector3(.0,.935,1.25),PI,{"on":"wall" if People.SEAT[who]>0. else "bench","solid":false})
	for node: MeshInstance3D in shape.find_children("*","MeshInstance3D",true,false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# In here burn the dials and the roof lamp, which the lamps of the town know nothing of.
	for m: ShaderMaterial in shape.materials:
		var kept := {}
		for key in ["weave","thread","folds","tile","lay","dye","rough","deep","steep","fuzz","wet","sees","stripe","breath"]: kept[key] = m.get_shader_parameter(key)
		m.shader = preload("res://town/ride/cab/rider.gdshader")
		for key in kept: if kept[key]!=null: m.set_shader_parameter(key,kept[key])
		_cloths.append(m)
	riders[who] = shape

## Nobody, and the seat is wet and its belt done up.
func nobody(yes: bool) -> void:
	alone = yes
	_finish.set_shader_parameter("soaked",1. if yes else 0.)
	if yes and not _belt: _belt = _buckled()
	if _belt: _belt.visible = yes

func _buckled() -> MeshInstance3D:
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var lock := Vector3(.255,.992,.215)
	var ring := Vector3(.768,1.55,.405)
	var foot := Vector3(.715,.965,.300)
	# Over the shoulder and across the lap, as tight as if it held somebody.
	_strap(tool,[ring,ring.lerp(lock,.5)+Vector3(0.,-.006,-.012),lock],Vector3(-.25,.35,-.9),.046,CLOTH)
	_strap(tool,[lock,Vector3(.33,.995,.150),Vector3(.55,.993,.155),foot],Vector3(0.,.75,-.66),.046,CLOTH)
	_strap(tool,[lock+Vector3(-.045,-.035,.012),lock+Vector3(.030,.018,-.008)],Vector3(-.3,.5,-.8),.058,Color(.10,.10,.10))
	_strap(tool,[lock+Vector3(-.038,-.026,.004),lock+Vector3(-.022,-.014,.001)],Vector3(-.3,.5,-.8),.030,Color(.75,.05,.03))
	tool.generate_tangents()
	var it := MeshInstance3D.new(); it.mesh = tool.commit(); it.name = "Belt"
	it.layers = (_parts.Cab as MeshInstance3D).layers
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.material_override = _finish
	add_child(it)
	return it

const CLOTH := Color(.55,.54,.50)
func _strap(tool: SurfaceTool, points: Array, face: Vector3, wide: float, tint: Color) -> void:
	var weave := _uv_near(Vector3(.25,.946,.24))
	var n := face.normalized()
	for i in points.size()-1:
		var a: Vector3 = points[i]; var b: Vector3 = points[i+1]
		var side := (b-a).cross(n).normalized()*wide*.5
		var up := side.cross(b-a).normalized()
		if up.dot(n)<0.: up = -up
		var four := [a-side,b-side,b+side,a+side]
		# Seen from both sides.
		for order: Array in [[0,1,2,0,2,3],[0,2,1,0,3,2]]:
			for k: int in order:
				tool.set_normal(up); tool.set_color(Color(tint.r,tint.g,tint.b,.5)); tool.set_uv2(Vector2.ZERO)
				tool.set_uv(weave+Vector2(.0015*float(k in [1,2]),.0015*float(k>1)))
				tool.set_custom(0,Color(.8,.8,.3,.9)); tool.add_vertex(four[k])

## Where on the sheet the thing lies that is nearest to a point of the cab.
func _uv_near(p: Vector3) -> Vector2:
	var arrays: Array = (_parts.Cab as MeshInstance3D).mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var best := 0
	for i in points.size():
		if points[i].distance_squared_to(p)<points[best].distance_squared_to(p): best = i
	return arrays[Mesh.ARRAY_TEX_UV][best]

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
	var before := _beat
	if running: _beat += dt/PERIOD
	if before<.5 and _beat>=.5: tops += 1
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
	_finish.set_shader_parameter("body",body)
	_finish.set_shader_parameter("dials",dials)
	_finish.set_shader_parameter("dome",dome)
	for m in _cloths:
		m.set_shader_parameter("body",body); m.set_shader_parameter("dials",dials); m.set_shader_parameter("dome",dome)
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
