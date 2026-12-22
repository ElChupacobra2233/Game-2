extends Node3D
## Full-shift remote spillway board. The simulation is authoritative, even after a transfer.
signal action_requested(id: String)
signal close_requested
signal feedback_requested(id: String)

const ANNEX := preload("res://world/line_room.gd").LAYER
const HOUSING := preload("res://desk/spillway.glb")
const PRINT := preload("res://desk/instrument.png")
const TEXTURE := preload("res://desk/bakelite.png")
const Display := preload("res://desk/terminal.gd")
const PLATE := Vector3(0.,1.148,.151)
const TILT := -.286
const ROUTES := ["HOLD","NORTH","MILL","SOUTH"]
const FLOODS := ["PRESSURE RISES","WETS RIDGE CUT","WETS PACKING SPUR","WETS EAST BANK CAMP"]
const INDICATORS := ["Mains","Battery","Alarm","Ready","Route0","Route1","Route2","Route3","Selected"]
const COLD := Color("3e423b")
const WHITE := Color("fff7d5")
const AMBER := Color("ffad36")
const RED := Color("ff4b16")
const GREEN := Color("8deaa4")
const HEIGHT := .847
const WIDTH := 1.494
const STANDOFF := 1.146
const SET := 4
const BACK := 5

var _housing: Node3D
var _dial: MeshInstance3D
var _rate: MeshInstance3D
var _sled: MeshInstance3D
var _keys: Array[MeshInstance3D] = []
var _rest: Array[Vector3] = []
var _selected_home := Vector3.ZERO
var _materials := {}
var _lamps := {}
var _head_display := Display.new(true)
var _rate_display := Display.new(true)
var _ticker := Display.new(true)
var _camera: Camera3D
var _return_camera: Camera3D
var _light: SpotLight3D
var _focused := false
var _controller := false
var _stick_locked := false
var _entry := 0.
var _last_size := Vector2.ZERO
var _hover := -1
var _pressed := -1
var _press_time := 0.
var _flash_time := 0.
var _notice := ""
var _chapter := 1
var _gate := -1
var _choice := 0
var _head := 9.1
var _trend := 0.
var _needle_head := 9.1
var _needle_trend := 0.
var _battery := false
var _fault := false
var _first := true
var _board_basis := Basis(Vector3.RIGHT,TILT)

func _ready() -> void:
	name = "Spillway"
	position = Vector3(2.18,0.,4.52)
	_housing = HOUSING.instantiate()
	add_child(_housing)
	for mesh in _housing.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(i)
			var key := source.resource_name
			if not _materials.has(key):
				_materials[key] = _paint(key,source)
			mesh.set_surface_override_material(i,_materials[key])
	_dial = _housing.get_node("HeadNeedle")
	_rate = _housing.get_node("TrendNeedle")
	_sled = _housing.get_node("Selection")
	_selected_home = _sled.position
	for key in ["Key0","Key1","Key2","Key3","SetKey","ReturnKey"]:
		var cap: MeshInstance3D = _housing.get_node(key)
		_keys.append(cap)
		_rest.append(cap.position)
	_head_display.set_shader_parameter("phosphor",Color("ffd16b"))
	_rate_display.set_shader_parameter("phosphor",Color("91efc1"))
	_ticker.set_shader_parameter("phosphor",Color("a7e4da"))
	var body := StaticBody3D.new()
	add_child(body)
	body.set_meta("action","telemetry")
	for box in [[Vector3(0,.384,.0),Vector3(1.41,.768,.619)],[PLATE-_board_basis.z*.063,Vector3(1.423,.812,.207)]]:
		var collider := CollisionShape3D.new()
		collider.position = box[0]
		if box[0].y > 1.:
			collider.rotation.x = TILT
		var shape := BoxShape3D.new()
		shape.size = box[1]
		collider.shape = shape
		body.add_child(collider)
	_camera = Camera3D.new()
	_camera.near = .025
	_camera.far = 280.
	add_child(_camera)
	_camera.current = false
	_camera.transform = Transform3D(_board_basis,PLATE+_board_basis.z*STANDOFF)
	_light = SpotLight3D.new()
	add_child(_light)
	_light.position = Vector3(-.117,1.95,.843)
	_light.look_at(to_global(PLATE))
	_light.light_color = Color("ffeac5")
	_light.light_specular = .19
	_light.spot_angle = 55.
	_light.spot_angle_attenuation = .85
	_light.spot_attenuation = 1.
	_light.spot_range = 2.02
	# It stands in the line room, under that wing's own lamps.
	for part: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false): part.layers = ANNEX
	_light.light_cull_mask = ANNEX
	sync({})
	_first = true

func _paint(key: String, source: StandardMaterial3D) -> Material:
	match key:
		"HeadReadout": return _head_display
		"RateReadout": return _rate_display
		"Marquee": return _ticker
	var mat: StandardMaterial3D = source.duplicate()
	# Some glTF imports disable vertex albedo on single-tone needle meshes.
	mat.vertex_color_use_as_albedo = true
	if key in INDICATORS:
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.
		mat.albedo_color = COLD
	elif key in ["Ivory","PanelInk","RouteInk"]:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.albedo_texture = PRINT
		mat.roughness = .72
		mat.albedo_color = Color(.78,.78,.78) if key=="Ivory" else Color(.85,.85,.85)
		mat.emission_enabled = true
		mat.emission_texture = PRINT
		mat.emission = Color("fff0db")
		mat.emission_energy_multiplier = .34 if key=="Ivory" else .3
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	else:
		mat.albedo_texture = TEXTURE
		mat.roughness_texture = TEXTURE
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		mat.roughness = minf(1.,mat.roughness*1.31+.048)
	return mat

func _lamp(key: String, color: Color) -> void:
	if _lamps.get(key,null)==color:
		return
	_lamps[key] = color
	var mat: StandardMaterial3D = _materials[key]
	var lit := color != COLD
	mat.albedo_color = color.darkened(.62) if lit else COLD
	mat.emission = color
	mat.emission_energy_multiplier = (.85 if _battery else 1.1) if lit else 0.

func sync(state: Dictionary) -> void:
	var data: Dictionary = state.get("panel",{})
	var chapter := int(state.get("chapter",1))
	var gate := clampi(int(data.get("gate",0)),0,3)
	var head := clampf(float(data.get("head",9.1)),7.,12.)
	var trend := clampf(float(data.get("trend",0.)),-.5,.5)
	var battery: bool = data.get("battery",not state.get("power",true))
	var fault: bool = data.get("fault",false)
	# While focused, the input device can change the legend between readings.
	if not _focused and not _first and chapter==_chapter and gate==_gate and \
			head==_head and trend==_trend and battery==_battery and fault==_fault:
		return
	_chapter = chapter
	if _first or (gate!=_gate and (_choice==_gate or not _focused)):
		_choice = gate
	_gate = gate
	_head = head
	_trend = trend
	if _first or battery!=_battery:
		_battery = battery
		_lamps.clear()
		_light.light_energy = .45 if battery else .67
		for display in [_ticker,_head_display,_rate_display]:
			display.set_shader_parameter("brightness",.82 if battery else 1.)
	_fault = fault
	_head_display.write("%05.2f"%_head)
	_rate_display.write("%+.2f"%_trend)
	if _first:
		_needle_head = _head
		_needle_trend = _trend
		_sled.position.x = _selected_home.x + _choice*.25
		_first = false
	_refresh()

func _refresh() -> void:
	_lamp("Mains", COLD if _battery else GREEN)
	_lamp("Battery", AMBER if _battery else COLD)
	_lamp("Alarm", RED if _head>=11.2 else (AMBER if _fault or _head>=10.5 else COLD))
	_lamp("Ready", GREEN if _chapter>=2 else COLD)
	_lamp("Selected",AMBER if _focused else COLD)
	for j in 4:
		_lamp("Route"+str(j),WHITE if j==_gate else (AMBER if _focused and j==_choice else COLD))
	var row: String
	if _flash_time>0.:
		row = _notice
	elif not _focused:
		row = ("BACKUP" if _battery else "ON LINE") + "     /     ACTIVE: " + ROUTES[_gate]
	elif _chapter<2:
		row = "VIEW ONLY  /  LOCAL AUTHORITY REQUIRED  /  BACK"
	elif _choice!=_gate:
		row = ROUTES[_choice]+" - "+FLOODS[_choice]+"    /    "+("A" if _controller else "E")+" TO SET"
	elif _controller:
		row = "LEFT / RIGHT  SELECT     A  SET     B  BACK"
	else:
		row = "1-4  SELECT     E  SET     ESC  BACK"
	_ticker.write((" ".repeat(maxi(0,(49-row.length())/2))+row).rpad(49))

func prompt() -> String:
	return "Spill control   /   "+ROUTES[_gate]+"   %0.2f m"%_head

func enter(camera: Camera3D) -> void:
	if _focused:
		return
	_return_camera = camera
	_choice = _gate
	_focused = true
	_controller = false
	_stick_locked = false
	_hover = -1
	_flash_time = 0.
	_entry = .22
	_frame()
	_camera.make_current()
	_refresh()

func leave() -> void:
	if not _focused:
		return
	_focused = false
	if is_instance_valid(_return_camera):
		_return_camera.make_current()
	else:
		_camera.clear_current()
	_hover = -1
	_choice = _gate
	_flash_time = 0.
	_refresh()

func _frame() -> void:
	_last_size = get_viewport().get_visible_rect().size
	var aspect := _last_size.x/maxf(1.,_last_size.y)
	var span := maxf(HEIGHT,WIDTH/aspect)
	_camera.fov = rad_to_deg(2.*atan(span*.5/STANDOFF))+2.5*pow(_entry/.22,2.)

func _process(delta: float) -> void:
	if _focused and (_entry>0. or _last_size!=get_viewport().get_visible_rect().size):
		_entry = maxf(0.,_entry-delta)
		_frame()
	if _flash_time>0.:
		_flash_time = maxf(0.,_flash_time-delta)
		if _flash_time<=0.:
			_refresh()
	_press_time = maxf(0.,_press_time-delta)
	_needle_head = lerpf(_needle_head,_head,1.-exp(-4.5*delta))
	_needle_trend = lerpf(_needle_trend,_trend,1.-exp(-7.2*delta))
	_dial.basis = Basis(_board_basis.z,deg_to_rad(135.-54.*(_needle_head-7.)))
	_rate.basis = Basis(_board_basis.z,deg_to_rad(-82.*_needle_trend))
	_sled.position.x = move_toward(_sled.position.x,_selected_home.x+.25*_choice,delta*2.71)
	for j in _keys.size():
		var stroke := -.009 if j==_gate else 0.
		if _focused and j==_hover:
			stroke += .004
		if _press_time>0. and j==_pressed:
			stroke = -.018
		var stop := _rest[j] + _board_basis.z*stroke
		if not _keys[j].position.is_equal_approx(stop):
			_keys[j].position = _keys[j].position.move_toward(stop,delta*.3)

func _pick(pixel: Vector2) -> int:
	# Resolve the visible cap planes rather than the wider cabinet collision hull.
	var origin := to_local(_camera.project_ray_origin(pixel))
	var direction := global_basis.inverse()*_camera.project_ray_normal(pixel)
	origin = _board_basis.inverse()*(origin-PLATE)
	direction = _board_basis.inverse()*direction
	if absf(direction.z)<.001:
		return -1
	var point := origin+direction*((.052-origin.z)/direction.z)
	if absf(point.y-.321)<.044 and absf(point.x-.541)<.098:
		return BACK
	if absf(point.y+.201)<.069:
		if absf(point.x-.51)<.115:
			return SET
		for i in 4:
			if absf(point.x-(-.511+.25*i))<.117:
				return i
	# The illuminated route legend is also a physical shortcut to that selection.
	point = origin+direction*((.01-origin.z)/direction.z)
	if point.x>.061 and point.x<.63:
		for i in 4:
			if absf(point.y-(.164-.072*i))<.036:
				return i
	return -1

func _select(index: int) -> void:
	_choice = posmod(index,4)
	_hover = _choice
	_pressed = _choice
	_press_time = .10
	_flash_time = 0.
	feedback_requested.emit("slider")
	_refresh()

func _set_route() -> void:
	if _press_time>0. and _pressed==SET:
		return
	_pressed = SET
	_press_time = .15
	if _chapter<2:
		feedback_requested.emit("latch")
		_notice = "LOCKED   /   CONTROL NOT YET TRANSFERRED"
		_flash_time = 1.45
		_refresh()
		return
	feedback_requested.emit("gate")
	action_requested.emit("telemetry:"+str(_choice))
	_notice = "COMMAND SENT   /   "+ROUTES[_choice]
	_flash_time = 1.16
	_refresh()

func _notification(what: int) -> void:
	if _focused and what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_hover = -1
		_stick_locked = false

func handle(event: InputEvent) -> bool:
	if not _focused:
		return false
	if event is InputEventMouseMotion:
		_hover = _pick(event.position)
		if _controller:
			_controller = false
			_refresh()
		return true
	if event is InputEventMouseButton and event.pressed:
		_controller = false
		if event.button_index == MOUSE_BUTTON_RIGHT:
			close_requested.emit()
			return true
		if event.button_index == MOUSE_BUTTON_LEFT:
			var index := _pick(event.position)
			match index:
				SET: _set_route()
				BACK: close_requested.emit()
				0,1,2,3: _select(index)
			return true
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_X:
		_controller = true
		if absf(event.axis_value)<.3:
			_stick_locked = false
		elif not _stick_locked and absf(event.axis_value)>.58:
			_stick_locked = true
			_select(_choice+signi(roundi(event.axis_value)))
		return true
	if event is InputEventJoypadButton and event.pressed:
		_controller = true
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP: _select(_choice-1)
			JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN: _select(_choice+1)
			JOY_BUTTON_A: _set_route()
			JOY_BUTTON_B: close_requested.emit()
			_: return false
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		_controller = false
		match k:
			KEY_LEFT,KEY_A,KEY_UP,KEY_W: _select(_choice-1)
			KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S: _select(_choice+1)
			KEY_1,KEY_2,KEY_3,KEY_4: _select(k-KEY_1)
			KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4: _select(k-KEY_KP_1)
			KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _set_route()
			KEY_ESCAPE: close_requested.emit()
			_: return false
		return true
	return false
