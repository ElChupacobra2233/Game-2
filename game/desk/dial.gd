extends Node3D
## Four-digit pushbutton exchange. Digits, DTMF and resulting calls belong to the shift UI.
signal digit_requested(value: String)
signal feedback_requested(id: String)
signal close_requested

const Keys := preload("res://controls.gd")
const Stock := preload("res://world/stock.gd")
const PAD_SHADER := preload("res://desk/dial_keys.gdshader")
const LCD_SHADER := preload("res://desk/dial_window.gdshader")
const BUTTONS := preload("res://desk/dial_keys.png")
const GUIDE := preload("res://desk/dial_keyboard.png")
const GUIDE_PAD := preload("res://desk/dial_pad.png")
const ACTIONS := ["1","2","3","4","5","6","7","8","9","DEL","0","CALL"]
const ROWS := ["row_0","row_1","row_2","row_3"]
const CENTER := Basis(Vector3.UP,.851)*Vector3(0.,.0696,-.0085)
const PLANE := .0375
const DEPTH := .411
const TARGET := Vector3(-.042,.034,.029)
const NORMAL := Vector3(.049,.918,.395)
const FRAME_WIDTH := .398
const FRAME_HEIGHT := .215
const DURATION := .235
const HANGUP := 12
## The computer stands close on the right of the telephone and the keyboard in
## front of it. The hand comes up between them: its turn over the middle column,
## how much that changes to the columns beside it on the first row, and its rise
## over the keyboard at the last.
## tools/desk/dial_reach.gd feels for everything it could go through.
const TURN := Vector3(-1.54,.54,.335)
const ELBOW := Vector3(-.335,.89,.205)	# In the room, where the forearm comes from.
## Between two keys the finger waits here, from the middle of the 2, and turned
## so far: clear of the last column, so that every figure can be read.
const WAITING := Vector3(.078,.094,.168)
const ASIDE := -1.15
## Whoever dials on does not take the hand away. The finger stays over the key it
## has pressed, raised by so much, for so many seconds. It goes aside after that,
## or as soon as another key is pointed at.
const RAISED := Vector3(-.004,.016,.009)
const LINGER := .6

var switches := ShaderMaterial.new()
var lcd := ShaderMaterial.new()
var memo: Stock
var focused := false
var reduced := false
var _body: MeshInstance3D
var _card: MeshInstance3D
var _card_origin := Vector3.ZERO
var _axes := Basis(Vector3.UP,.851)*Basis(Vector3.RIGHT,.42120967)
var _camera: Camera3D
var _return_camera: Camera3D
var _controller := false
var _focus := -1
var _digits := ""
var _connected := ""
var _echo_digits := ""
var _echo_key := -1
var _echo_reduced := false
var echo_ember := 0.
var _last_size := Vector2.ZERO
var _entry := 0.
var _stick := Vector2.ZERO
var _stick_held := false
var _travel := PackedFloat32Array()
var _hold := PackedFloat32Array()
var _animating := false
var _dim := false
var _sculpt: GDScript
var _index: Node3D
var _settled := false
var _age := 0.
var _linger := 0.
var _start := Vector3.ZERO
var _struck := -1
var _show_hands := false
var _mouldings: Array = [switches]

func _init() -> void:
	switches.shader = PAD_SHADER
	switches.set_shader_parameter("keyprint",BUTTONS)
	switches.set_shader_parameter("up_axis",_axes.y)
	lcd.shader = LCD_SHADER
	var card := StandardMaterial3D.new()
	card.albedo_texture = GUIDE
	card.albedo_color = Color(.72,.72,.72)
	card.roughness = .64
	card.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	card.emission_enabled = true
	card.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	card.emission_texture = GUIDE
	card.emission = Color("fff2df")
	memo = Stock.from(card)
	_tint_card()
	_hold.resize(12)
	_travel.resize(12)

func equip(body: MeshInstance3D, shells: Array = []) -> void:
	_mouldings.append_array(shells)
	_body = body
	_card = body.get_node("DialCard")
	_card_origin = _card.position
	_card.visible = false
	set_process(false)

func _notification(what: int) -> void:
	# Neutral stick events can go to the pause menu or another window.
	if focused and what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_stick = Vector2.ZERO
		_stick_held = false

func enter(camera: Camera3D, digits: String, controller := false) -> void:
	clear_echo()
	if not focused:
		focused = true
		_return_camera = camera
		_entry = .0 if reduced else DURATION
		if _camera == null:
			_camera = Camera3D.new()
			add_child(_camera)
			_camera.near = .0175
			_camera.far = 280.
		_camera.make_current()
		_card.visible = true
		_stick = Vector2.ZERO
		_stick_held = false
		_frame()
	_controller = not controller
	_device(controller)
	_focus_key(4 if controller else -1)
	switches.set_shader_parameter("focused",true)
	lcd.set_shader_parameter("active",true)
	lcd.set_shader_parameter("focused",true)
	lcd.set_shader_parameter("reduced",reduced)
	update_digits(digits)
	set_process(true)

func leave() -> void:
	if not focused:
		return
	focused = false
	_withdraw()
	if is_instance_valid(_return_camera):
		_return_camera.make_current()
	else:
		_camera.clear_current()
	_card.visible = false
	_entry = 0.
	_focus_key(-1)
	switches.set_shader_parameter("focused",false)
	switches.set_shader_parameter("valid",false)
	lcd.set_shader_parameter("focused",false)
	_show_connection()
	_hold.fill(0.)
	_travel.fill(0.)
	_animate(.0)
	set_process(false)

func connected(number: String) -> void:
	if _connected == number:
		return
	clear_echo()
	_connected = number
	if not focused:
		_show_connection()

func _show_connection() -> void:
	if not _connected.is_empty():
		update_digits(_connected)
	else:
		lcd.set_shader_parameter("values",Vector4i(-1,-1,-1,-1))
	lcd.set_shader_parameter("active",not _connected.is_empty())
	lcd.set_shader_parameter("ready",not _connected.is_empty())

func _register(digits: String) -> Vector4i:
	var values := Vector4i(-1,-1,-1,-1)
	for i in digits.length():
		values[i] = digits.unicode_at(i)-48
	return values

func update_digits(digits: String) -> void:
	_digits = digits.left(4)
	lcd.set_shader_parameter("values",_register(_digits))
	lcd.set_shader_parameter("cursor",float(_digits.length()))
	var complete := _digits.length()==4
	lcd.set_shader_parameter("ready",complete)
	switches.set_shader_parameter("valid",complete and focused)

## The line repeats a gesture without ever going off hook. It shares the moving
## switches and LCD with the dialer, never its input, digit buffer or signals.
func echo(digits: String, press: int, steady: bool) -> void:
	if focused or not _connected.is_empty():
		return
	var key := (10 if press==0 else press-1) if press>=0 and press<=9 else -1
	if digits.is_empty() and key<0:
		clear_echo()
		return
	if digits==_echo_digits and key==_echo_key and steady==_echo_reduced:
		return
	if digits.length()>4:
		clear_echo()
		return
	for i in digits.length():
		if digits.unicode_at(i)<48 or digits.unicode_at(i)>57:
			clear_echo()
			return
	if key>=0 and (key!=_echo_key or digits!=_echo_digits):
		_travel[key] = .24
	if key!=_echo_key or key>=0:
		_animating = true
	_echo_digits = digits
	_echo_key = key
	_echo_reduced = steady
	lcd.set_shader_parameter("echoing",true)
	lcd.set_shader_parameter("active",true)
	lcd.set_shader_parameter("ready",false)
	lcd.set_shader_parameter("values",_register(digits))
	switches.set_shader_parameter("steady",steady)

func clear_echo() -> void:
	if _echo_key<0 and _echo_digits.is_empty():
		return
	_echo_key = -1
	_echo_digits = ""
	echo_ember = 0.
	lcd.set_shader_parameter("echoing",false)
	_show_connection()
	_travel.fill(0.)
	_animate(0.)

func tick_echo(delta: float) -> void:
	if _echo_key<0 and _echo_digits.is_empty():
		return
	if _animating:
		_animate(delta)
	var target := .14 if _echo_reduced else (.29 if _echo_key>=0 else .082)
	var rate := 32. if target>echo_ember else 9.
	echo_ember = lerpf(echo_ember,target,1.-exp(-delta*rate))

func _frame() -> void:
	_last_size = get_viewport().get_visible_rect().size
	var aspect := _last_size.x/maxf(1.,_last_size.y)
	var span := maxf(FRAME_HEIGHT,FRAME_WIDTH/aspect)
	var e := smoothstep(0.,1.,_entry/DURATION)
	var origin := _body.to_global(CENTER+_axes*TARGET)
	_camera.global_position = origin+_body.global_basis*_axes*NORMAL.normalized()*DEPTH
	_camera.look_at(origin,-(_body.global_basis*_axes.z))
	_camera.fov = rad_to_deg(2.*atan(span*.5/DEPTH))+e*6.
	_card.position = _card_origin + _axes.x*.103*e

func _process(delta: float) -> void:
	if not focused:
		return
	if _entry>0. or _last_size!=get_viewport().get_visible_rect().size:
		_entry = maxf(0.,_entry-delta)
		_frame()
	if _animating:
		_animate(delta)
	_finger(delta)

func _animate(delta: float) -> void:
	_animating = false
	for i in 12:
		var down := _hold[i]>0. or i==_echo_key
		_hold[i] = maxf(0.,_hold[i]-delta)
		_travel[i] = move_toward(_travel[i],1. if down else 0.,delta*(35. if down else 18.))
		if _hold[i]>.0 or (i==_echo_key and _travel[i]<1.) or (i!=_echo_key and _travel[i]>.0):
			_animating = true
	for j in 4:
		switches.set_shader_parameter(ROWS[j],Vector3(_travel[j*3],_travel[j*3+1],_travel[j*3+2]))

func _device(controller: bool) -> void:
	if controller == _controller:
		return
	_controller = controller
	memo.albedo_texture = GUIDE_PAD if controller else GUIDE
	memo.emission_texture = memo.albedo_texture
	if controller and (_focus<0 or _focus>=12):
		_focus_key(4)

func illumination(bright: bool) -> void:
	_settled = false
	_dim = not bright
	switches.set_shader_parameter("dim",_dim)
	_tint_card()

func _tint_card() -> void:
	memo.emission_energy_multiplier = (.46 if _dim else .14)+(.24 if _focus==HANGUP else .0)

func _focus_key(index: int) -> void:
	if _focus==index:
		return
	_focus = index
	_linger = minf(_linger,maxf(0.,_age-.103))
	switches.set_shader_parameter("cursor",index)
	_tint_card()

func _pick(pixel: Vector2) -> int:
	var from := _axes.inverse()*(_body.to_local(_camera.project_ray_origin(pixel))-CENTER)
	var ray := _axes.inverse()*_body.global_basis.inverse()*_camera.project_ray_normal(pixel)
	if absf(ray.y)<.001:
		return -1
	var point := from+ray*((PLANE-from.y)/ray.y)
	var col := roundi(point.x/.034)+1
	var row := roundi(point.z/.026)
	if col>=0 and col<=2 and row>=0 and row<=3:
		return col+3*row
	point = from+ray*((.0146-from.y)/ray.y)
	var shift := (_card.position-_card_origin).dot(_axes.x)
	if absf(point.x+.157-shift)<.046 and absf(point.z-.0785)<.011:
		return HANGUP
	return -1

func _activate(index: int) -> void:
	if index==HANGUP:
		close_requested.emit()
		return
	if index<0 or index>=12:
		return
	_strike(index)
	_hold[index] = .088
	_travel[index] = .39
	_animating = true
	feedback_requested.emit("dial_key")
	digit_requested.emit(ACTIONS[index])

func _move(dx: int, dy: int) -> void:
	if _focus<0 or _focus>=12:
		_focus_key(4)
		return
	var col := posmod(_focus%3+dx,3)
	var row := posmod(_focus/3+dy,4)
	_focus_key(col+3*row)

func handle(event: InputEvent) -> bool:
	if not focused:
		return false
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>.1 or not _controller:
			_device(false)
			_focus_key(_pick(event.position))
		return true
	if event is InputEventMouseButton and event.pressed:
		_device(false)
		if event.button_index==MOUSE_BUTTON_RIGHT:
			close_requested.emit()
			return true
		if event.button_index==MOUSE_BUTTON_LEFT:
			_focus_key(_pick(event.position))
			_activate(_focus)
			return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		_stick[event.axis] = event.axis_value
		var amount := maxf(absf(_stick.x),absf(_stick.y))
		if amount<.31:
			_stick_held = false
		elif amount>.57 and not _stick_held:
			_device(true)
			_stick_held = true
			if absf(_stick.x)>absf(_stick.y):
				_move(roundi(_stick.x),0)
			else:
				_move(0,roundi(_stick.y))
		return true
	if event is InputEventJoypadButton and event.pressed:
		_device(true)
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: _move(-1,0)
			JOY_BUTTON_DPAD_RIGHT: _move(1,0)
			JOY_BUTTON_DPAD_DOWN: _move(0,1)
			JOY_BUTTON_DPAD_UP: _move(0,-1)
			JOY_BUTTON_A: _activate(_focus)
			JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER: _activate(9)
			JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER: _activate(11)
			JOY_BUTTON_B: close_requested.emit()
			_: return false
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		_device(false)
		var k: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		var number := Keys.digit(event)
		if number>=KEY_0 and number<=KEY_9:
			_activate(ACTIONS.find(str(number-KEY_0)))
			return true
		if k>=KEY_KP_0 and k<=KEY_KP_9:
			_activate(ACTIONS.find(str(k-KEY_KP_0)))
			return true
		match k:
			KEY_E,KEY_ENTER,KEY_KP_ENTER: _activate(11)
			KEY_BACKSPACE,KEY_DELETE: _activate(9)
			KEY_LEFT,KEY_A: _move(-1,0)
			KEY_RIGHT,KEY_D: _move(1,0)
			KEY_UP,KEY_W: _move(0,-1)
			KEY_DOWN,KEY_S: _move(0,1)
			KEY_SPACE: _activate(_focus)
			KEY_ESCAPE: close_requested.emit()
			_: return false
		return true
	return false

## The person on the return line can depress the switches. Only a real
## input in the dial close-up ever calls _strike or places a finger.
func show_hands(enabled: bool, movement: float) -> void:
	var active := enabled and movement>0.
	if active==_show_hands:
		return
	_show_hands = active
	if not active:
		_withdraw()
	elif _sculpt==null:
		# Load with the picking hand at shift start. Instancing waits for
		# the close-up so the idle desk has no extra moving shadow casters.
		_sculpt = load("res://desk/tap.gd")

func _withdraw() -> void:
	_settled = false
	_struck = -1
	if _index!=null and _index.visible:
		_index.visible = false
		for material in _mouldings:
			material.set_shader_parameter("pad_shadow",0.)

func _strike(id: int) -> void:
	if not _show_hands or _index==null or not _index.visible:
		return
	_settled = false
	_struck = id
	_linger = LINGER
	_age = 0.
	_start = _index.global_position

func _keytop(id: int) -> Vector3:
	var y := PLANE-.00027+(.00055 if id==_focus else 0.)-.0054*_travel[id]
	var local := Vector3((id%3-1)*.0318+.0004,y,(id/3)*.026-.0014)
	return _body.to_global(CENTER+_axes*local)

func _finger(delta: float) -> void:
	if not _show_hands or _entry>0.:
		return
	if _index==null:
		_index = _sculpt.new()
		add_child(_index)
	var frame := _body.global_basis*_axes
	var x := frame.x.normalized()
	var z := frame.z.normalized()
	var axes := Basis(x,z.cross(x),z)
	var rest := _body.to_global(CENTER+_axes*WAITING)
	var hovering := _focus>=0 and _focus<12
	if hovering:
		rest += axes*Vector3(-.004,.004,(_focus/3-3)*.0036)
	if _settled and _index.global_position.is_equal_approx(rest):
		return
	_settled = false
	if not _index.visible:
		_start = rest+axes*Vector3(.050,.044,.060)
		_age = 0.
	_age += delta
	var flex := 1.
	var press := 0.
	var tip: Vector3
	var reach := .0
	if _struck>=0:
		var down := smoothstep(.0,.052,_age)
		var lift := smoothstep(.103,.2,_age)
		var left := .103+maxf(0.,_age-.103-_linger)*.6
		var cap := _keytop(_struck)
		var over := cap+axes*RAISED
		reach = down*(1.-lift)
		var chord := _start.distance_to(cap)
		var crown := clampf(.24*chord,.009,.024)
		# Round the corner of the computer: over the keys first and then up to the switch,
		# and back the same way, towards the operator before it goes aside.
		var there := Vector3(smoothstep(.0,.034,_age),down,smoothstep(.018,.052,_age))
		var back := Vector3(smoothstep(.165,.249,left),smoothstep(.103,.235,left),smoothstep(.114,.200,left))
		tip = _start+axes*(((cap-_start)*axes)*there+RAISED*lift+((rest-over)*axes)*back)
		var up := smoothstep(.103,.249,left)
		tip += axes.y*(crown*4.*down*(1.-down)+.024*3.*up*(1.-up))
		press = _travel[_struck]*reach
		flex = 1.-reach
		if left>=.249:
			_struck = -1
	else:
		var from: Vector3 = _index.global_position if _index.visible else _start
		tip = from.lerp(rest,1.-exp(-24.*delta))
		if from.distance_squared_to(rest)<.00000001:
			tip = rest
			_settled = true
	var center := _body.to_global(CENTER+_axes.y*PLANE)
	var off := (tip-center)*axes
	var low := smoothstep(.0,.078,off.z)
	var angle := lerpf(TURN.x-TURN.y*(1.-low)*clampf(off.x/.052,-1.,1.),ASIDE,smoothstep(.012,.045,off.y)*smoothstep(.03,.09,off.z))
	flex *= smoothstep(.004,.016,off.y)
	_index.place(tip,axes,angle,flex,press,TURN.z*low)
	_index.lean(ELBOW)
	var inverse := _index.global_transform.affine_inverse()
	for material in _mouldings:
		material.set_shader_parameter("tap_space",inverse)
		material.set_shader_parameter("pad_shadow",.12+.88*reach)
