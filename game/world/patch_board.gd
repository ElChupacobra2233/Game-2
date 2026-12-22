extends "res://world/fixtures.gd"
## Battery-backed tie lines. The simulation owns all committed connections.
## Cursor motion and a lifted plug are local to this instrument.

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
const FONT := preload("res://ui/fonts/IBMPlexMono-Medium.ttf")
const TEST := 0
const CUT := 1
const FROM := 2
const TO := 3
const BACK := 4
var _keys: Array[Node3D] = []
var _plunger: Node3D
var _travel := 0.
var _viewport_size := Vector2.ZERO
var _led: Label3D
var _numbers: Array[Label3D] = []
var _check_display: Label3D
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
	_finish("joint","202727",.72,.11)
	_finish("jack","baa26a",.31,.45)
	_finish("empty","31342d",.68)
	_glow("focus","ffb434",.69)
	_glow("route","37ec87",.59)
	_glow("dc","ff8e28",.69)
	_glow("trace","ffad32",.69)
	for key in ["focus","route","dc","trace"]:
		_mat[key].albedo_color = _mat[key].albedo_color.darkened(.77)
	_build()
	_batch_static()
	_live()
	_light_up()
	sync([0,0,0,0,0,0])
	set_process(false)

func _row(n: int) -> float:
	return .255-.113*n

func _build() -> void:
	_b(self,Vector3(0,0,-.123),Vector3(2.22,1.33,.234),"iron")
	_b(self,Vector3(0,0,-.029),Vector3(2.14,1.258,.062),"grille")
	_card(self,Vector3(0,0,.005),Vector2(2.08,1.2),"tie_lines")
	_hit(self,Vector3(0,0,-.074),Vector3(2.18,1.31,.347),"patch")
	for s in [-1.,1.]:
		_b(self,Vector3(1.09*s,0,-.012),Vector3(.059,1.309,.123),"oak")
		_b(self,Vector3(0,.632*s,-.012),Vector3(2.142,.059,.123),"oak")
		for i in 5:
			_c(self,Vector3(s*1.009,-.546+i*.273,.011),.009,.013,"steel",true)
		for i in 3:
			_c(self,Vector3(-.961+i*.961,.57*s,.011),.008,.013,"steel",true)
	_c(self,Vector3(.949,.486,.009),.027,.024,"iron",true)
	_c(self,Vector3(.949,.486,.022),.018,.013,"dc",true)
	for i in 6:
		var y := _row(i)
		for s in [-1.,1.]:
			_c(self,Vector3(s*SOCKET,y,.016),.038,.024,"jack",true)
			_c(self,Vector3(s*SOCKET,y,.031),.032,.013,"iron",true)
			_c(self,Vector3(s*SOCKET,y,.041),.025,.008,"steel",true)
			_c(self,Vector3(s*SOCKET,y,.046),.021,.008,"rubber",true)
		for x in [-.911,-.765]:
			var key := _at(self,Vector3(x,y,0),0,true)
			_keys.append(key)
			_b(key,Vector3(0,0,.029),Vector3(.119,.071,.046),"seal")
			_card(key,Vector3(0,0,.054),Vector2(.109,.062),"test_key" if x<-.8 else "cut_key")
		_c(self,Vector3(-.673,y,.016),.014,.02,"grille",true)
	_b(self,Vector3(.827,-.465,.029),Vector3(.223,.094,.045),"seal")
	_card(self,Vector3(.827,-.465,.054),Vector2(.211,.08),"exit_key")

func _tube(parent: Node3D, point: Vector3, material: String, tip := false) -> Node3D:
	var plug := _at(parent,point)
	_c(plug,Vector3(0,0,.045),.024,.053,"joint",true)
	_c(plug,Vector3(0,0,.075),.021,.046,material,true)
	_c(plug,Vector3(0,0,.101),.016,.015,"rubber",true)
	_c(plug,Vector3(0,0,.11),.012,.014,material,true)
	_c(plug,Vector3(0,0,.068),.0244,.004,"jack",true)
	_c(plug,Vector3(0,0,.082),.0218,.004,"seal",true)
	if tip:
		_c(plug,Vector3(0,0,.019),.019,.009,"jack",true)
		_c(plug,Vector3(0,0,-.002),.008,.039,"brass",true)
		for depth in [-.02,-.01]:
			_c(plug,Vector3(0,0,depth),.0084,.003,"rubber",true)
		_c(plug,Vector3(0,0,-.028),.008,.013,"brass",true,.006)
	return plug

func _number(text: String, p: Vector3, size: float, tint: String) -> Label3D:
	var glass := Label3D.new()
	add_child(glass)
	glass.text = text
	glass.position = p
	glass.font = FONT
	glass.font_size = 64
	glass.pixel_size = size / 64.
	glass.outline_size = 0
	glass.modulate = Color(tint)
	glass.shaded = false
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glass

func _live() -> void:
	_flex.shader = preload("res://world/wing_lead.gdshader")
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://world/lead_shade.gdshader")
	_flex.next_pass = shade.duplicate()
	var fixed := _at(self,Vector3.ZERO)
	_led = _number("",Vector3(-.161,-.448,.016),.046,"a3ffb2")
	_check_display = _number("",Vector3(.342,.488,.021),.039,"ffb358")
	_check_display.visible=false
	for i in 6:
		var material := "cord_"+str(i)
		_finish(material,COLORS[i],.52).next_pass = shade
		var wire := MeshInstance3D.new()
		add_child(wire)
		wire.material_override = _mat[material]
		wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cables.append(wire)
		_tube(fixed,Vector3(-SOCKET,_row(i),0),material)
		var plug := _tube(self,Vector3(SOCKET,_row(i),0),material,true)
		_batch_unit(plug)
		_plugs.append(plug)
		_lamps.append(_c(self,Vector3(-.673,_row(i),.029),.01,.009,"empty",true))
		_numbers.append(_number("--",Vector3(.91,_row(i),.018),.053,"ffd178"))
	_batch_unit(fixed)
	_focus = _at(self,Vector3.ZERO)
	_lifted = _at(self,Vector3.ZERO)
	for box in [_focus,_lifted]:
		var finish := "focus" if box==_focus else "route"
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				_b(box,Vector3(.5*x,.367*y,0),Vector3(.014,.286,.004),finish)
				_b(box,Vector3(.443*x,.50*y,0),Vector3(.129,.061,.004),finish)
		_batch_unit(box)
	_preview = MeshInstance3D.new()
	add_child(_preview)
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview.material_override = _flex
	_preview_end = MeshInstance3D.new()
	add_child(_preview_end)
	_preview_end.material_override = _hardware
	_preview_end.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Everything that changes its finish while the board is worked keeps its own
# node. From here on _mat holds these finishes as the light of the room has them.
func _light_up() -> void:
	for key in ["empty","focus","route","dc","trace","cord_0","cord_1","cord_2","cord_3","cord_4","cord_5"]:
		_mat[key] = _dressed(_mat[key])
	for i in 6: _cables[i].material_override = _mat["cord_"+str(i)]
	for key in _keys: _furnish(key)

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
			_cables[i].mesh = _lead(i,destination)
			_plugs[i].position.y = _row(destination)
	for i in 6:
		var from := _patch.find(i+1)
		_numbers[i].text = "%02d"%(from+1) if from>=0 else "--"
	_refresh()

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
	# Cables hang at different depths to prevent a coincident crossing.
	var cache_key := source*6+destination
	if _cache.has(cache_key):
		return _cache[cache_key]
	var start := Vector3(-SOCKET,_row(source),.108)
	var end := Vector3(SOCKET,_row(destination),.108)
	var bow := Vector3(.057,-.067-.009*source,.064+.023*source)
	var a1 := start+bow
	var a2 := end+bow*Vector3(-1,1,1)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := Vector3.UP
	for step in 31:
		var t := float(step)/30.
		var center := start.bezier_interpolate(a1,a2,end,t)
		var gradient := 3.*((a1-start)*(1.-t)*(1.-t)+(a2-a1)*(2.*t*(1.-t))+(end-a2)*t*t)
		var tangent := gradient.normalized()
		tool.set_uv(Vector2(t,gradient.length()))
		tool.set_tangent(Plane(tangent,1.))
		x = (x-tangent*x.dot(tangent)).normalized()
		var y := tangent.cross(x)
		for i in 8:
			var normal := x*cos(TAU*i/8.) + y*sin(TAU*i/8.)
			tool.set_normal(normal)
			tool.add_vertex(center+normal*.0074)
			if step>0:
				var a := (step-1)*8+i
				var b := (step-1)*8+(i+1)%8
				for v in [a,a+8,b,b,a+8,b+8]:
					tool.add_index(v)
	_cache[cache_key] = tool.commit()
	return _cache[cache_key]

func _deform(tip: Node3D, row: int, swing: float) -> void:
	var boot := tip.transform*Vector3(0,0,.108)
	for material in [_flex,_flex.next_pass]:
		material.set_shader_parameter("travel",boot-Vector3(SOCKET,_row(row),.108))
		material.set_shader_parameter("sway",swing)

func _snap() -> void:
	if _seating<0:
		return
	var line := _seating
	_seating = -1
	_cables[line].material_override = _mat["cord_"+str(line)]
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
			_deform(tip,_seat_row,.019*sin(36.*_seat_time)*exp(-9.*_seat_time))

func _process(delta: float) -> void:
	_loose_end(delta)
	if is_instance_valid(_camera) and _camera.get_viewport().get_visible_rect().size != _viewport_size:
		_place(_camera)
	if _plunger:
		_travel = maxf(0.,_travel-delta)
		_plunger.position.z = -.018*smoothstep(0.,.129,_travel)
		if _travel<=0.:
			_plunger = null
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
	if _plunger:
		_plunger.position.z = 0.
		_plunger = null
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
	_focus.position = Vector3([-.911,-.765,-.5,.65,.827][_index.x],-.465 if _index.x==BACK else _row(_index.y),.064)
	_focus.scale = Vector3([.132,.132,.364,.669,.238][_index.x],.108 if _index.x==BACK else .099,1.)
	if _selected>=0:
		_lifted.position = Vector3(-.5,_row(_selected),.063)
		_lifted.scale = Vector3(.364,.099,1.)
	if _preview.visible:
		_preview.mesh = _lead(_selected,_index.y)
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
		if _plunger:
			_plunger.position.z = 0.
		_plunger = _keys[2*i+cell.x]
		_plunger.position.z = -.018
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
			_flex.set_shader_parameter("jacket",_mat["cord_"+str(i)].albedo_color)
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
