extends Node3D
## Detented four-channel receiver. Communications and their consequences stay in main.
signal tune_requested(frequency: String)
signal feedback_requested(id: String)

const Keys := preload("res://controls.gd")
const PLATE := preload("res://desk/vhf_plate.png")
const LABEL := preload("res://desk/vhf_closed.png")
const KEYS := preload("res://desk/vhf_keyboard.png")
const PAD := preload("res://desk/vhf_pad.png")
const CHANNELS := ["155.7","154.3","162.4","150.9"]
const ORIGIN := Vector3(-.035,.661,-.318)
const YAW := -.048
const WHEEL := Vector3(-.137,.164,.211)
const KEY0 := Vector3(-.062,.135,.186)
const PITCH := .063
# The printed legend is recessed into a 282 mm wide stamped cover.
const CARD_PITCH := .06716
const CARD_OFFSET := .00455
const KNOB := 4
const DEPTH := .74
const DURATION := .235
const POSITION := Vector3(-.608,.442,.857)
const DRAG := 32.
var ink := StandardMaterial3D.new()
var legend := StandardMaterial3D.new()
var focused := false
var _axes := Basis(Vector3.UP,YAW)
var _camera: Camera3D
var _return_camera: Camera3D
var _guide: MeshInstance3D
var _line: StandardMaterial3D
var _lamps: Array[StandardMaterial3D] = []
var _keys: Array[MeshInstance3D] = []
var _rest: Array[Vector3] = []
var _caps: Array[StandardMaterial3D] = []
var _battery := false
var _controller := false
var _selected := -1
var _hover := -1
var _pressed := -1
var _hold := 0.
var _entry := 0.
var _last_size := Vector2.ZERO
var _dragging := false
var _moved := false
var _anchor := Vector2.ZERO
var _twist := .0
var preview := .0
var _reach: Node3D
var _mark: MeshInstance3D
var _hands := false
var _lamp := false
var _overhead := false

func styling(hands: bool, lamp: bool, overhead: bool) -> void:
	_hands = hands
	_lamp = lamp
	_overhead = overhead
	if not hands and _reach!=null:
		_reach.hide_finger()

func _touch(index: int) -> void:
	if not _hands or _entry>0.: return
	if _reach==null:
		_reach = load("res://desk/radio_reach.gd").new()
		add_child(_reach)
	_reach.reach(index,_mark.basis)


func _init() -> void:
	for m in [ink,legend]:
		m.roughness = .74
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.emission_enabled = true
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color("fff1d0")
	ink.albedo_texture = PLATE
	ink.emission_texture = PLATE
	ink.albedo_color = Color(.859,.859,.859)
	_guide_art()

func equip(model: Node3D, materials: Dictionary) -> void:
	_mark = model.get_node("TuningMark")
	_guide = model.get_node("RadioGuide")
	_line = materials.IndexLamp
	_line.emission_enabled = true
	_line.emission = Color("ffb853")
	_line.albedo_color = Color("b7a16f")
	for i in 4:
		var button: MeshInstance3D = model.get_node("Preset"+str(i))
		var decal: StandardMaterial3D = ink.duplicate()
		_keys.append(button)
		_rest.append(button.position)
		for j in button.mesh.get_surface_count():
			if button.get_surface_override_material(j)==ink:
				button.set_surface_override_material(j,decal)
		_caps.append(decal)
		var lamp: StandardMaterial3D = materials["Band"+str(i)]
		lamp.emission_enabled = true
		_lamps.append(lamp)
	_fold()
	_display()
	set_process(false)

func _guide_art() -> void:
	legend.albedo_color = Color(.859,.859,.859) if focused else Color(.56,.56,.56)
	legend.albedo_texture = (PAD if _controller else KEYS) if focused else LABEL
	legend.emission_texture = legend.albedo_texture

func _device(controller: bool) -> void:
	if _controller!=controller:
		_controller = controller
		_guide_art()
		if controller:
			_hovered(-1)

func _fold() -> void:
	var progress := smoothstep(0.,1.,_entry/DURATION) if focused else 1.
	_guide.basis = Basis(_axes.x,lerpf(-.229,-PI*.5,progress))

func _display() -> void:
	_line.emission_energy_multiplier = .99 if _hover==KNOB else .62
	ink.emission_energy_multiplier = (.57 if _battery else .34) if focused else .143
	legend.emission_energy_multiplier = (.46 if _battery else .19) if focused else .02
	for i in 4:
		var active := i==_selected
		var hot := i==_hover
		var lamp := _lamps[i]
		lamp.emission = Color("ff9735") if active else Color("ffebbe")
		lamp.emission_energy_multiplier = .94 if active else (.59 if hot else 0.)
		lamp.albedo_color = Color("8d4730") if active else Color("302d21")
		var cap := _caps[i]
		cap.emission = Color("fff0cc") if hot else (Color("ffaf45") if active else Color("ffe6c2"))
		cap.emission_energy_multiplier = ((.61 if _battery else .38) + (.29 if hot else .0)) if focused else (.13 if active else .053)
		cap.albedo_color = (Color("efb973") if active else Color("bdc0b4")) if focused else (Color("9d8461") if active else Color("887e68"))

func _hovered(index: int) -> void:
	if _hover!=index:
		_hover = index
		_display()

func _notification(what: int) -> void:
	# Dropping a captured knob must not act like clicking it on return.
	if focused and what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_dragging = false
		_twist = .0
		preview = .0
		_hovered(-1)
		if _reach!=null: _reach.hide_finger()

func power(mains: bool) -> void:
	_battery = not mains
	_display()

func tune(frequency: String) -> float:
	var index := CHANNELS.find(frequency)
	if index>=0 and index!=_selected:
		_selected = index
		_display()
		if not focused:
			_motion(1.)
	return 1.896 - 1.264*maxi(0,_selected)

func enter(camera: Camera3D, frequency: String, controller := false, reduced := false) -> void:
	if not focused:
		_return_camera = camera
		focused = true
		_entry = .0 if reduced else DURATION
		if _camera==null:
			_camera = Camera3D.new()
			add_child(_camera)
			_camera.near = .023
			_camera.far = 280.
		_camera.make_current()
		_frame()
		_fold()
		set_process(true)
	_controller = controller
	_guide_art()
	tune(frequency)
	_display()

func leave() -> void:
	if not focused:
		return
	focused = false
	if _reach!=null: _reach.hide_finger()
	_dragging = false
	_twist = .0
	preview = .0
	_hover = -1
	_hold = 0.
	if is_instance_valid(_return_camera):
		_return_camera.make_current()
	else:
		_camera.clear_current()
	_guide_art()
	_display()
	_motion(1.)
	_fold()
	set_process(false)

func _frame() -> void:
	_last_size = get_viewport().get_visible_rect().size
	# Dialogue occupies the other half of the 1280-wide design canvas.
	var density := clampf((_last_size.x*.5-54.)/.454,560.,1290.)
	var offset := minf(_last_size.x*.215,275.)/density
	var center := to_global(ORIGIN+_axes*Vector3(offset,.171,.161))
	_camera.global_position = center+global_basis*_axes*POSITION.normalized()*DEPTH
	_camera.look_at(center,global_basis.y)
	_camera.fov = rad_to_deg(2.*atan(_last_size.y*.5/(density*DEPTH)))+3.*pow(_entry/DURATION,2.)

func _motion(delta: float) -> void:
	for i in 4:
		var travel := -.004 if i==_selected else 0.
		if _hold>0. and _pressed==i:
			travel = -.009
		elif i==_hover:
			travel += .0019
		var target := _rest[i]+_axes.z*travel
		_keys[i].position = _keys[i].position.move_toward(target,delta*.276)

func _process(delta: float) -> void:
	if _entry>0. or _last_size!=get_viewport().get_visible_rect().size:
		_entry = maxf(0.,_entry-delta)
		_fold()
		_frame()
	_hold = maxf(0.,_hold-delta)
	# The first part of a drag takes up spring tension. There is no
	# channel change or audio event until the physical detent is reached.
	preview = move_toward(preview,_twist,delta*11.4)
	_motion(delta)
	if _reach!=null and _reach.target>=0:
		_reach.advance(delta,global_basis*_axes,to_global(ORIGIN+_axes*WHEEL),_keys,_mark.basis,_dragging,_lamp,_overhead)

func _pick(pixel: Vector2) -> int:
	var eye := _camera.project_ray_origin(pixel)
	var dir := _camera.project_ray_normal(pixel)
	var from := _axes.inverse()*(to_local(eye)-ORIGIN)
	var ray := _axes.inverse()*global_basis.inverse()*dir
	if absf(ray.z)<.001:
		return -1
	var point := from+ray*((WHEEL.z-from.z)/ray.z)
	if point.distance_to(WHEEL)<.042:
		return KNOB
	point = from+ray*((KEY0.z-from.z)/ray.z)
	if absf(point.y-KEY0.y)<.023:
		var i := roundi((point.x-KEY0.x)/PITCH)
		if i in [0,1,2,3]:
			return i
	# The laminated guide also doubles as a large target for each channel.
	from = _axes.inverse()*_guide.to_local(eye)
	ray = _axes.inverse()*_guide.global_basis.inverse()*dir
	if absf(ray.z)>.001:
		point = from+ray*((CARD_OFFSET-from.z)/ray.z)
		if point.y>.032 and point.y<.102 and absf(point.x)<CARD_PITCH*2.:
			return clampi(floori(point.x/CARD_PITCH+2.),0,3)
	return -1

func _choose(index: int, preset: bool, dragging := false) -> void:
	# A deliberate new input takes the knob out of the mouse's custody.
	# Releasing the old mouse press must not advance one more channel.
	if not dragging and _dragging:
		_dragging = false
		_twist = .0
		preview = .0
	var n := posmod(index,4)
	_pressed = n if preset else -1
	_hold = .106 if preset else 0.
	if not dragging:
		_touch(n if preset else KNOB)
	feedback_requested.emit("radio_preset" if preset else "radio_knob")
	tune_requested.emit(CHANNELS[n])

func _drag_to(pixel: Vector2) -> void:
	# Motion events can cover several detents. Land on the requested
	# channel once, retaining the distance already turned toward the next.
	var change := pixel-_anchor
	var travel := change.x-change.y
	# An off-axis drag can have zero net twist and must suppress the click.
	if change.length_squared()>25. or absf(travel)>5.:
		_moved = true
	# Content scaling leaves fractional pixels. Tolerate float rounding
	# when the projected displacement lands exactly on a stop.
	var steps := int((travel+signf(travel)*.0001)/DRAG)
	if steps!=0:
		_anchor.x += steps*DRAG
		travel -= steps*DRAG
		preview = .0
		if steps%CHANNELS.size()!=0:
			_choose(_selected+steps,false,true)
	_twist = -.412*clampf(travel/DRAG,-1.,1.)

func handle(event: InputEvent) -> bool:
	if not focused:
		return false
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>.1 or not _controller:
			_device(false)
			_hovered(_pick(event.position))
		if _dragging:
			_drag_to(event.position)
			return true
		return _hover>=0
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and _dragging:
			# A quick flick may begin and end between motion samples.
			_drag_to(event.position)
			_dragging = false
			_twist = .0
			if not _moved:
				var center := _camera.unproject_position(to_global(ORIGIN+_axes*WHEEL))
				_choose(_selected+(1 if _anchor.x>=center.x else -1),false)
			return true
		if not event.pressed or event.position.x>=_last_size.x*.5:
			return false
		_device(false)
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_choose(_selected+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),false)
			return true
		if event.button_index==MOUSE_BUTTON_LEFT:
			var index := _pick(event.position)
			if index==KNOB:
				_touch(KNOB)
				_dragging = true
				_twist = .0
				_moved = false
				_anchor = event.position
				return true
			if index>=0:
				_choose(index,true)
				return true
	if event is InputEventJoypadButton and event.pressed:
		_device(true)
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			_choose(_selected+(-1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1),false)
			return true
	if event is InputEventKey and event.pressed and not event.echo:
		_device(false)
		var key: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		var number := Keys.digit(event)
		if number>=KEY_1 and number<=KEY_4:
			_choose(number-KEY_1,true)
			return true
		if key>=KEY_KP_1 and key<=KEY_KP_4:
			_choose(key-KEY_KP_1,true)
			return true
		if key in [KEY_Q,KEY_E]:
			_choose(_selected+(-1 if key==KEY_Q else 1),false)
			return true
	return false
