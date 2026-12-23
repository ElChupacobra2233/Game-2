extends "res://world/fixtures.gd"
## Battery-backed tie lines. The simulation owns all committed connections.
## Cursor motion and a lifted plug are local to this instrument.
##
## What does not move is a fixture of the line room, modelled by
## tools/station/wing_gear.py over the sheet that wing_board.py draws. Keys and
## counters are part of it and move by a uniform.

const Wing := preload("res://world/wing.gd")
const Goods := preload("res://world/wing_stock.gd")

signal action_requested(id: String)
signal feedback_requested(id: String)
signal close_requested

const ORIGINS := ["DAM","SPUR","GRANGE","EAST","DESK","OLD"]
const RETURNS := ["SHERIFF","FIRE","TOWER","MEDIC","TAPE","SHUNT"]
const COLORS := ["d7452a","d79e31","60ad74","4f9fcb","ddd2aa","9a5377"]
const SOCKET := .354
const CHECK_LINES := {
	"ready":"TEST %02d / TOWER CHECK",
	"ridge":"%02d ON / NORTH WINDOW",
	"seen":"TEST %02d / DROP CARRIER",
	"lot":"%02d OFF / WEST WINDOW",
	"booth":"%02d / WEST LOT  0188"
}
const JEWEL := preload("res://world/wing_jewel.gdshader")
const MARK := preload("res://world/wing_mark.gdshader")
const LEAD := preload("res://world/wing_lead.gdshader")
const CAST := preload("res://world/lead_shade.gdshader")
## Half as thick as a cord, and as the shell of a plug.
const CORD := .0062
const SHELL := .0156
const LINE_GLASS := Rect2(-.936,-.490,1.552,.078)
const CHECK_GLASS := Rect2(.084,.455,.540,.066)
const TEST := 0
const CUT := 1
const FROM := 2
const TO := 3
const BACK := 4
var _pressed := Vector2i(-1,-1)
var _travel := 0.
var _viewport_size := Vector2.ZERO
var _led: Readout
var _numbers: Array[Counter] = []
var _places := PackedFloat32Array()
var _check_display: Readout
var _prompt_line := -1
var _task := ""
var _source := -1
var _steady := false
var _cables: Array[MeshInstance3D] = []
var _plugs: Array[Node3D] = []
var _lamps: Array[MeshInstance3D] = []
var _focus: Node3D
var _lifted: Node3D
var _preview: MeshInstance3D
var _preview_end: MeshInstance3D
var _flex := ShaderMaterial.new()
var _flex_shade := ShaderMaterial.new()
var _cast := ShaderMaterial.new()
var _tip_velocity := Vector3.ZERO
var _seating := -1
var _seat_row := -1
var _seat_time := 0.
var _seat_from := Vector3.ZERO
var _seat_yaw := 0.
var _testing := -1
var _camera: Camera3D
var _old_pose: Transform3D
var _old_fov := 63.
var _index := Vector2i(FROM,0)
var _selected := -1
var _stick := Vector2i.ZERO
var _patch: Array = []
var _pulse := 0.
var _status_time := 0.
var _cache := {}

## One line of characters behind glass. It answers to the names of a label.
class Readout extends MeshInstance3D:
	const Display := preload("res://desk/terminal.gd")
	const Hall := preload("res://world/hall.gd")
	const SMOKED := preload("res://world/wing_display.gdshader")
	var _glass := Display.new(true)
	var _columns := 1
	var text := "":
		set(value):
			text = value
			_glass.write((" ".repeat(maxi(0,(_columns-value.length())/2))+value).rpad(_columns))

	## The characters are lower than the glass, so its picture runs on past them.
	## The doorway behind the player stands in the glass at the place called door.
	func fit(glass: Rect2, columns: int, high: float, tint: Color, door: Vector2) -> Readout:
		_columns = columns
		_glass.shader = SMOKED
		_glass.set_shader_parameter("phosphor",tint)
		_glass.set_shader_parameter("grit",Hall.GRIT)
		_glass.set_shader_parameter("pane",Vector4(glass.position.x,glass.position.y,glass.size.x,glass.size.y))
		_glass.set_shader_parameter("door",door)
		var over := (glass.size.y/high-1.)*.5
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3.BACK)
		for corner in [Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(0,0)]:
			tool.set_uv(Vector2(corner.x,lerpf(1.+over,-over,corner.y)))
			tool.add_vertex(Vector3(glass.position.x+glass.size.x*corner.x,glass.position.y+glass.size.y*corner.y,0.))
		mesh = tool.commit()
		material_override = _glass
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return self

## The two drums in one window of the FROM column.
class Counter extends RefCounted:
	var text := "--"

	func place(drum: int) -> float:
		return float(text[drum].to_int()) if text[drum].is_valid_int() else 10.

func _kit() -> String:
	return "res://world/wing_set.glb"

func _lit(path: String) -> Shader:
	return Wing.shader(path)

func _stuff(stock: StandardMaterial3D) -> float:
	return Goods.stuff(stock)

func _is_hardware(mat: StandardMaterial3D) -> bool:
	return not Goods.laid(mat) and super(mat)

func _ready() -> void:
	_traced = true
	_weathered = true
	if _mat.is_empty():
		_palette()
		Goods.fill(self)
	_finish("empty","1f2b24",.13)
	_glow("focus","ffb434",.77)
	_glow("lift","37ec87",.59)
	_glow("route","37ec87",.69)
	_glow("dc","ff8e28",.69)
	_glow("trace","ffad32",.69)
	_build()
	_live()
	_light_up()
	sync([0,0,0,0,0,0])
	set_process(false)

func _row(n: int) -> float:
	return .255-.113*n

func _build() -> void:
	_hit(self,Vector3(0,0,-.074),Vector3(2.18,1.31,.347),"patch")

func _plug(p: Vector3, line: int) -> Node3D:
	var plug := _at(self,p)
	_fixture(plug,"plug")
	var dye := _finish("collar_"+str(line),Color(COLORS[line]).darkened(.2).to_html(false),.9)
	dye.resource_name = "cord"
	_c(plug,Vector3(0,0,.046),.0161,.0092,"collar_"+str(line),true)
	_batch_unit(plug)
	return plug

func _jewel(p: Vector3, key: String, size := 1.) -> MeshInstance3D:
	var cap := _piece(self,_modelled("jewel")[0][1],p,key)
	cap.scale = Vector3.ONE*size
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cap

func _wire(finish: Material, shade: Material) -> MeshInstance3D:
	var wire := MeshInstance3D.new()
	add_child(wire)
	wire.material_override = finish
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fall := MeshInstance3D.new()
	wire.add_child(fall)
	fall.material_override = shade
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return wire

func _live() -> void:
	for m in [_flex_shade,_cast]: m.shader = CAST
	_led = Readout.new().fit(LINE_GLASS,50,.056,Color("86f5c2"),Vector2(-.742,-.4577))
	_check_display = Readout.new().fit(CHECK_GLASS,24,.050,Color("ffac46"),Vector2(.262,.4753))
	_led.position.z = .0024
	_check_display.position.z = .0024
	add_child(_led)
	add_child(_check_display)
	_check_display.visible = false
	_jewel(Vector3(.949,.486,.003),"dc",1.5)
	for i in 6:
		_finish("cord_"+str(i),COLORS[i],.9)
		_cables.append(_wire(_mat["cord_"+str(i)],_cast))
		_plugs.append(_plug(Vector3(SOCKET,_row(i),0),i))
		_lamps.append(_jewel(Vector3(-.673,_row(i),0),"empty"))
		_numbers.append(Counter.new())
	_places.resize(12)
	_places.fill(10.)
	_focus = _frame("focus")
	_lifted = _frame("lift")
	_preview = _wire(_flex,_flex_shade)
	_preview_end = MeshInstance3D.new()
	add_child(_preview_end)
	_preview_end.material_override = _hardware
	_preview_end.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _frame(finish: String) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2,1.2)
	var frame := _piece(self,quad,Vector3.ZERO,finish)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return frame

# Everything that changes its finish while the board is worked keeps its own
# node. From here on _mat holds these finishes as the light of the room has them.
func _light_up() -> void:
	var cords := range(6).map(func(i: int) -> String: return "cord_"+str(i))
	for key in ["empty","focus","lift","route","dc","trace"]+cords:
		var made := _dressed(_mat[key])
		made.shader = LEAD if key in cords else MARK if key in ["focus","lift"] else JEWEL
		_mat[key] = made
	_flex.shader = LEAD
	_flex.set_shader_parameter("grit",Goods.Hall.GRIT)
	for i in 6:
		_mat[cords[i]].set_shader_parameter("grit",Goods.Hall.GRIT)
		_cables[i].material_override = _mat[cords[i]]
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if part.material_override is StandardMaterial3D: part.material_override = _mat[part.material_override.resource_name]

func sync(paths: Array) -> void:
	if _patch == paths:
		return
	_patch = paths.duplicate()
	_patch.resize(6)
	for i in 6:
		var destination := clampi(int(_patch[i]) if _patch[i]!=null else 0,0,6)-1
		_patch[i] = destination+1
		var wired := destination >= 0
		_cables[i].visible = wired
		_plugs[i].visible = wired
		_lamp(i)
		if wired:
			_string(_cables[i],i,destination)
			_plugs[i].position.y = _row(destination)
	for i in 6:
		var from := _patch.find(i+1)
		_numbers[i].text = "%02d"%(from+1) if from>=0 else "--"
	if _camera==null or _steady: _roll(11.)
	_refresh()

## Both panes hold the open doorway of the room behind the player. This is where
## the free edge of the door cuts it off, on the scale of the room's own z.
func behind(edge: float) -> void:
	for glass: ShaderMaterial in [_led.material_override,_check_display.material_override,_surface.get(_mat.get("board"))]:
		if glass: glass.set_shader_parameter("leaf_edge",edge)

# The host owns the result of every TEST. This second window reports the
# carrier state without covering the current destination or replacement.
func tower_check(lamp: Dictionary, reduced: bool) -> void:
	if _steady!=reduced:
		_steady=reduced
		if reduced:
			_mat.trace.emission_energy_multiplier=.69
			_mat.focus.emission_energy_multiplier=.77
	var step: String = lamp.get("stage","idle")
	var source := int(lamp.get("source",0))-1
	if step==_task and source==_source:
		return
	_task=step
	_source=source
	var previous := _prompt_line
	_prompt_line=-1
	_check_display.visible = CHECK_LINES.has(step) and source>=0 and source<6
	if _check_display.visible:
		_check_display.text=CHECK_LINES[step]%(source+1)
		if step in ["ready","seen"]:
			_prompt_line=source
	else:
		_check_display.text=""
	if previous>=0:
		_lamp(previous)
	if _prompt_line>=0:
		_lamp(_prompt_line)

func _lamp(i: int) -> void:
	if _testing==i:
		_lamps[i].material_override = _mat.dc
	elif i==_prompt_line:
		_lamps[i].material_override = _mat.trace
	else:
		_lamps[i].material_override = _mat.route if _patch[i]>0 else _mat.empty

func _probe(line: int) -> void:
	var last := _testing
	_testing = line
	if last>=0:
		_lamp(last)
	if line>=0:
		_lamp(line)

func _lead(source: int, destination: int) -> Mesh:
	var cache_key := source*6+destination
	if _cache.has(cache_key):
		return _cache[cache_key][0]
	# Cords hang at different depths to prevent a coincident crossing. Each has as
	# much slack as it can have without hanging over the line of the readout.
	var start := Vector3(-SOCKET,_row(source),.108)
	var end := Vector3(SOCKET,_row(destination),.108)
	var bow := Vector3(.057,-.158-.013*source,.064+.023*source)
	while bow.y<-.040 and _lowest(start,end,bow)<-.392: bow.y += .006
	_cache[cache_key] = [_braid(start,end,bow),_fall(start,end,bow)]
	return _cache[cache_key][0]

## The cord between its plugs and the shadow that belongs to it.
func _string(wire: MeshInstance3D, source: int, destination: int) -> void:
	wire.mesh = _lead(source,destination)
	(wire.get_child(0) as MeshInstance3D).mesh = _cache[source*6+destination][1]

func _hang(start: Vector3, end: Vector3, bow: Vector3, t: float) -> Vector3:
	return start.bezier_interpolate(start+bow,end+bow*Vector3(-1,1,1),end,t)

func _pull(start: Vector3, end: Vector3, bow: Vector3, t: float) -> Vector3:
	var a1 := start+bow
	var a2 := end+bow*Vector3(-1,1,1)
	return 3.*((a1-start)*(1.-t)*(1.-t)+(a2-a1)*(2.*t*(1.-t))+(end-a2)*t*t)

## Where the deepest point of a cord stands on the board, as the eye has it.
func _lowest(start: Vector3, end: Vector3, bow: Vector3) -> float:
	var low := 0.
	for step in 17:
		var p := _hang(start,end,bow,step/16.)
		low = minf(low,p.y/(1.-p.z/1.423))
	return low

func _braid(start: Vector3, end: Vector3, bow: Vector3) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := Vector3.UP
	for step in 31:
		var t := float(step)/30.
		var center := _hang(start,end,bow,t)
		var gradient := _pull(start,end,bow,t)
		var tangent := gradient.normalized()
		tool.set_uv(Vector2(t,gradient.length()))
		tool.set_tangent(Plane(tangent,1.))
		x = (x-tangent*x.dot(tangent)).normalized()
		var y := tangent.cross(x)
		for i in 8:
			var normal := x*cos(TAU*i/8.) + y*sin(TAU*i/8.)
			tool.set_normal(normal)
			tool.add_vertex(center+normal*CORD)
			if step>0:
				var a := (step-1)*8+i
				var b := (step-1)*8+(i+1)%8
				for v in [a,a+8,b,b,a+8,b+8]:
					tool.add_index(v)
	return tool.commit()

## Four ribbons, one for each lamp in the hood. The shader lays them where the
## shadow falls. The plug on the right belongs to them, the other never moves
## and is in the traced light.
func _fall(start: Vector3, end: Vector3, bow: Vector3) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for lamp in 4:
		for step in 20:
			var t := minf(step/16.,1.)
			var center := _hang(start,end,bow,t)
			var gradient := _pull(start,end,bow,t)
			if step>16:
				center.z = [.090,.050,.022][step-17]
				gradient = Vector3.FORWARD*gradient.length()
			for side in 2:
				tool.set_color(Color(lamp/3.,side,(SHELL if step>16 else CORD)/.02))
				tool.set_uv(Vector2(t,gradient.length()))
				tool.set_tangent(Plane(gradient.normalized(),1.))
				tool.add_vertex(center)
			if step>0:
				for v in [count-2,count,count-1,count-1,count,count+1]: tool.add_index(v)
			count += 2
	var made := tool.commit()
	# The shader moves every point, up to a whole board away.
	made.custom_aabb = AABB(Vector3(-1.1,-1.2,0.),Vector3(2.2,2.,.4))
	return made

func _deform(tip: Node3D, row: int, swing: float) -> void:
	var boot := tip.transform*Vector3(0,0,.108)
	for material in [_flex,_flex_shade]:
		material.set_shader_parameter("travel",boot-Vector3(SOCKET,_row(row),.108))
		material.set_shader_parameter("sway",swing)

func _snap() -> void:
	if _seating<0:
		return
	var line := _seating
	_seating = -1
	_cables[line].material_override = _mat["cord_"+str(line)]
	(_cables[line].get_child(0) as MeshInstance3D).material_override = _cast
	_plugs[line].rotation.y = 0.
	if _patch[line]>0:
		_plugs[line].position = Vector3(SOCKET,_row(_patch[line]-1),0.)

func _loose_end(delta: float) -> void:
	if _preview.visible:
		# A critically damped spring follows a rapid change of destination.
		# An occupied jack needs extra clearance in front of its old plug.
		var occupied := _patch.find(_index.y+1)
		var depth := .157 if occupied>=0 and occupied!=_selected else .103
		var target := Vector3(SOCKET-.046,_row(_index.y)*(1.-depth/1.42),depth)
		var gap := _preview_end.position-target
		var speed := 39.
		var decay := exp(-speed*delta)
		var rate := _tip_velocity+gap*speed
		_preview_end.position = target+(gap+rate*delta)*decay
		_tip_velocity = (_tip_velocity-rate*speed*delta)*decay
		_preview_end.rotation.y = -.47*smoothstep(.002,.095,_preview_end.position.z)
		_deform(_preview_end,_index.y,clampf(-.011*_tip_velocity.y,-.04,.04))
	elif _seating>=0:
		_seat_time += delta
		if _seat_time>=.41:
			_snap()
		elif _patch[_seating]==_seat_row+1:
			# The simulation makes the route live immediately. Let the lead
			# swing briefly after the plug bottoms out in its socket.
			var tip := _plugs[_seating]
			var row := _row(_seat_row)
			# Rapid keyboard navigation can connect to a remote row before
			# the lifted lead reaches it. Clear the other plugs on the way.
			var transit := .172 if absf(_seat_from.y-row)>.065 else 0.
			var start := _seat_from
			var yaw := _seat_yaw
			if transit>0.:
				var crossing := smoothstep(.05,transit,_seat_time)
				var lift := smoothstep(0.,.05,_seat_time)
				start.x = lerpf(start.x,SOCKET-.046,crossing)
				start.y = lerpf(start.y,row*.89,crossing)
				start.z = lerpf(start.z,.157,lift)
				yaw = lerpf(yaw,-.47,lift)
			var u := smoothstep(transit,transit+.118,_seat_time)
			tip.position = start.lerp(Vector3(SOCKET,row,0.),u)
			tip.rotation.y = lerpf(yaw,0.,u)
			_cables[_seating].material_override = _flex
			(_cables[_seating].get_child(0) as MeshInstance3D).material_override = _flex_shade
			_deform(tip,_seat_row,.019*sin(36.*_seat_time)*exp(-9.*_seat_time))

func _process(delta: float) -> void:
	_loose_end(delta)
	if is_instance_valid(_camera) and _camera.get_viewport().get_visible_rect().size != _viewport_size:
		_place(_camera)
	_roll(delta*13.)
	if _pressed.x>=0:
		_travel = maxf(0.,_travel-delta)
		_press(.018*smoothstep(0.,.129,_travel))
		if _travel<=0.:
			_pressed.x = -1
			_probe(-1)
	if not _steady:
		_pulse += delta
		_mat.focus.emission_energy_multiplier = .77+.13*sin(_pulse*4.)
		if _prompt_line>=0:
			_mat.trace.emission_energy_multiplier = .69+.256*sin(_pulse*3.23)
	if _status_time>0.:
		_status_time -= delta
		if _status_time<=0.:
			_refresh()

func _press(depth: float) -> void:
	if _surface.has(_mat.get("board")):
		_surface[_mat.board].set_shader_parameter("press",Vector4([-.911,-.765][_pressed.x],_row(_pressed.y),depth,.066))

## Turn the counters towards their figures, the short way round.
func _roll(reach: float) -> void:
	var turned := false
	for k in 12:
		var goal := _numbers[k/2].place(k%2)
		if is_equal_approx(_places[k],goal): continue
		var way := fposmod(goal-_places[k]+5.5,11.)-5.5
		_places[k] = goal if absf(way)<=reach else fposmod(_places[k]+signf(way)*reach,11.)
		turned = true
	if turned and _surface.has(_mat.get("drums")): _surface[_mat.drums].set_shader_parameter("place",_places)

func _place(camera: Camera3D) -> void:
	camera.global_transform = global_transform*Transform3D(Basis.IDENTITY,Vector3(0,0,1.423))
	var size := camera.get_viewport().get_visible_rect().size
	_viewport_size = size
	var height := maxf(1.483,2.38*size.y/maxf(1.,size.x))
	camera.fov = rad_to_deg(2.*atan(.5*height/1.421))

func enter(camera: Camera3D) -> void:
	if _camera == null:
		_old_pose = camera.transform
		_old_fov = camera.fov
	_camera = camera
	_place(camera)
	_index = Vector2i(FROM,0)
	_selected = -1
	_stick = Vector2i.ZERO
	_status_time = 0
	set_process(true)
	_refresh()

func leave() -> void:
	_snap()
	_probe(-1)
	if _pressed.x>=0:
		_press(0.)
		_pressed.x = -1
	_roll(11.)
	if is_instance_valid(_camera):
		_camera.transform = _old_pose
		_camera.fov = _old_fov
	_camera = null
	_selected = -1
	_status_time = 0.
	set_process(false)
	_refresh()

func _label_pair(source: int) -> String:
	if _patch[source] == 0:
		return "%s   /   OPEN"%ORIGINS[source]
	return "%s  >  %s"%[ORIGINS[source],RETURNS[_patch[source]-1]]

func _refresh() -> void:
	_focus.visible = _camera!=null
	_lifted.visible = _selected>=0
	_preview.visible = _selected>=0 and _index.x==TO
	_preview_end.visible = _preview.visible
	# Lift the selected lead off its original destination, but keep the
	# indicators live until the simulation confirms a new route.
	for i in 6:
		var connected: bool = _patch[i]>0 and not (_preview.visible and _selected==i)
		_cables[i].visible = connected
		_plugs[i].visible = connected
	if _camera==null:
		_led.text = "BOARD 02     /     %d OF 6 LINES IN USE"%(6-_patch.count(0))
		return
	_focus.position = Vector3([-.911,-.765,-.5,.6465,.827][_index.x],-.465 if _index.x==BACK else _row(_index.y),.0180)
	_focus.scale = Vector3([.143,.143,.378,.680,.250][_index.x],.118 if _index.x==BACK else .104,1.)
	if _selected>=0:
		_lifted.position = Vector3(-.5,_row(_selected),.0175)
		_lifted.scale = Vector3(.378,.104,1.)
	if _preview.visible:
		_string(_preview,_selected,_index.y)
		_loose_end(0.)
	if _status_time>0.:
		return
	var i := _index.y
	match _index.x:
		TEST: _led.text = "LISTEN TO   /   "+ORIGINS[i]
		CUT: _led.text = "CUT   /   "+_label_pair(i)
		FROM: _led.text = "SELECT   /   "+_label_pair(i)
		TO:
			if _selected<0:
				var old := _patch.find(i+1)
				_led.text = "CHOOSE AN INCOMING LINE FIRST" if old<0 else _label_pair(old)+"   /   IN USE"
			else:
				var old := _patch.find(i+1)
				_led.text = "ROUTE   %s  >  %s"%[ORIGINS[_selected],RETURNS[i]]
				if old>=0 and old!=_selected:
					_led.text += "   REPLACES "+ORIGINS[old]
		BACK: _led.text = "STEP BACK   /   CONNECTIONS STAY LIVE"

func _focus_cell(next: Vector2i) -> void:
	if next == _index:
		return
	_status_time = 0.
	_index = next
	_refresh()

func _move(direction: Vector2i) -> void:
	var next := _index
	if next.x == BACK:
		next = Vector2i(TO,5)
	elif direction.x!=0:
		next.x = clampi(next.x+direction.x,0,3)
	elif next.y==5 and direction.y>0:
		next = Vector2i(BACK,5)
	else:
		next.y = clampi(next.y+direction.y,0,5)
	_focus_cell(next)

func _under_pointer(point: Vector2) -> Vector2i:
	var start := to_local(_camera.project_ray_origin(point))
	var ray := global_basis.inverse()*_camera.project_ray_normal(point)
	if absf(ray.z)<.00001:
		return Vector2i(-1,-1)
	var local := start+ray*((.045-start.z)/ray.z)
	if absf(local.x-.827)<.136 and absf(local.y+.465)<.073:
		return Vector2i(BACK,5)
	var row := roundi((.255-local.y)/.113)
	if row<0 or row>5:
		return Vector2i(-1,-1)
	if absf(local.x+.911)<.074: return Vector2i(TEST,row)
	if absf(local.x+.765)<.074: return Vector2i(CUT,row)
	if -.691<local.x and local.x<-.288: return Vector2i(FROM,row)
	if .288<local.x and local.x<1.: return Vector2i(TO,row)
	return Vector2i(-1,-1)

func _tell(message: String) -> void:
	_status_time = 1.7
	_led.text = message

func _activate(cell: Vector2i) -> void:
	var i := cell.y
	if cell.x==TEST or cell.x==CUT:
		if _pressed.x>=0: _press(0.)
		_pressed = cell
		_press(.018)
		_travel = .173
	match cell.x:
		TEST:
			_probe(i)
			feedback_requested.emit("patch_test")
			action_requested.emit("test:"+str(i+1))
			_tell("MONITORING   /   "+ORIGINS[i])
		CUT:
			_snap()
			_probe(-1)
			_selected = -1
			_refresh()
			if _patch[i] != 0:
				feedback_requested.emit("patch_out")
				action_requested.emit("unplug:"+str(i+1))
				_tell("LINE RELEASED   /   "+ORIGINS[i])
			else:
				_tell(ORIGINS[i]+"   /   ALREADY OPEN")
		FROM:
			_snap()
			feedback_requested.emit("patch_lift")
			_selected = i
			_flex.set_shader_parameter("pigment",_mat["cord_"+str(i)].albedo_color)
			_preview_end.mesh = _plugs[i].get_child(0).mesh
			_preview_end.position = _plugs[i].position if _patch[i]>0 else Vector3(.156,_row(i)-.031,.157)
			_tip_velocity = Vector3.ZERO
			_index = Vector2i(TO, _patch[i]-1 if _patch[i]>0 else i)
			_status_time = 0.
			_refresh()
		TO:
			if _selected<0:
				_tell("CHOOSE AN INCOMING LINE FIRST")
				return
			var line := _selected
			_selected = -1
			_refresh()
			feedback_requested.emit("patch_in")
			_seating = line
			_seat_row = i
			_seat_time = 0.
			_seat_from = _preview_end.position
			_seat_yaw = _preview_end.rotation.y
			action_requested.emit("patch:%d:%d"%[line+1,i+1])
			_loose_end(0.)
			_tell("CONNECTED   /   %s  >  %s"%[ORIGINS[line],RETURNS[i]])
		BACK:
			close_requested.emit()

func handle(event: InputEvent) -> bool:
	if not is_instance_valid(_camera):
		return false
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var cell := _under_pointer(event.position)
		if cell.x<0:
			return false
		_focus_cell(cell)
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			_activate(cell)
		return true
	if event is InputEventJoypadMotion:
		if event.axis!=JOY_AXIS_LEFT_X and event.axis!=JOY_AXIS_LEFT_Y:
			return false
		var axis := 0 if event.axis==JOY_AXIS_LEFT_X else 1
		if absf(event.axis_value)<.35:
			_stick[axis]=0
		elif absf(event.axis_value)>.63 and _stick[axis]==0:
			_stick[axis]=int(signf(event.axis_value))
			_move(Vector2i(_stick.x,0) if axis==0 else Vector2i(0,_stick.y))
		return true
	var key := KEY_NONE
	var pad := -1
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
	elif event is InputEventJoypadButton and event.pressed:
		pad = event.button_index
	else:
		return false
	if key in [KEY_W,KEY_UP] or pad==JOY_BUTTON_DPAD_UP:
		_move(Vector2i.UP)
	elif key in [KEY_S,KEY_DOWN] or pad==JOY_BUTTON_DPAD_DOWN:
		_move(Vector2i.DOWN)
	elif key in [KEY_A,KEY_LEFT] or pad==JOY_BUTTON_DPAD_LEFT:
		_move(Vector2i.LEFT)
	elif key in [KEY_D,KEY_RIGHT] or pad==JOY_BUTTON_DPAD_RIGHT:
		_move(Vector2i.RIGHT)
	elif key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or pad==JOY_BUTTON_A:
		_activate(_index)
	elif key==KEY_T or pad==JOY_BUTTON_Y:
		_activate(Vector2i(TEST,_selected if _selected>=0 else _index.y))
	elif key in [KEY_DELETE,KEY_BACKSPACE,KEY_X] or pad==JOY_BUTTON_X:
		_activate(Vector2i(CUT,_selected if _selected>=0 else _index.y))
	else:
		return false
	return true
