extends Node3D
## Practical props at Bellwether. The simulation owns power, phone and document state.

signal action_requested(id: String)
signal digit_requested(digit: String)
signal tune_requested(frequency: String)
signal feedback_requested(id: String)
signal close_requested
signal dub_marked

const CONSOLE := preload("res://desk/console.glb")
const PRINTS := preload("res://desk/printshop.png")
const PHOTO := preload("res://art/photo.png")
const LATE_PHOTO := preload("res://art/photo_late.png")
const WALNUT := preload("res://desk/walnut.jpg")
const WEAR := preload("res://desk/bakelite.png")
const Display := preload("res://desk/terminal.gd")
const ReceiverLead := preload("res://desk/receiver_lead.gd")
const RADIO_FACE := Vector3(-.186895,0.,.98238)
const TAPE_AXIS := Vector3(.03503,.96160,.27219)

const LEDs := {
	"RedRing": Color("ff7424"), "BeigeRing": Color("ffc140"),
	"TapeLed": Color("ff4432"), "SystemLed": Color("61ff83"), "DiskLed": Color("f74b17"),
	"RadioLed": Color("ffbd43"), "Bulb": Color("ffd183"),
	"Reflector": Color("ffc871"), "Meter": Color("ffc772")
}

var _dialer := preload("res://desk/dial.gd").new()
var _vhf := preload("res://desk/vhf.gd").new()
var _telemetry
var _dub
var _dub_case: StaticBody3D
var _model: Node3D
var _mats := {}
var _display := Display.new()
var _tuner := Display.new(true)
var _task: SpotLight3D
var _spill: OmniLight3D
var _drawer: MeshInstance3D
var _drawer_handle: StaticBody3D
var _vu: MeshInstance3D
var _dial: MeshInstance3D
var _reels: Array[MeshInstance3D] = []
var _tape_playing := false
var _radio_playing := false
var _frequency := ""
var _next_angle := .0
var _dial_angle := 0.
var _bell_time := 0.
var _reduce_flashes := false
var _afterimage := false
var _reel_clock := 0.0
var _seek := 0.
var _chatter := .0
var _notepad
var _coffee := preload("res://desk/cup.gd").new()
var _fan: MeshInstance3D
var _blades: MeshInstance3D
var _phones := {}
var _power := true
var _lamp := false
var _missing := false
var _spinning := true
var _running := 1.0
var _open := false
var _hand := ""
var _hands := false
var _grip_script: Script
var _knock
var _sway := 0.
var _danger := 0.
var _quiet := false
var _ring := ""
var _lift_red := 0.
var _elevation := 0.
var _suspension := ShaderMaterial.new()
var _red_grip: StaticBody3D
var _initialized := false
var _elapsed := 0.0
var _swing := 0.0

func _ready() -> void:
	_model = CONSOLE.instantiate()
	add_child(_model)
	# Keep material state independent between saves and in-editor previews.
	for mesh in _model.find_children("*","MeshInstance3D",true,false):
		_apply_materials(mesh)
	add_child(_vhf)
	_vhf.equip(_model,_mats)
	_vhf.tune_requested.connect(tune_requested.emit)
	_vhf.feedback_requested.connect(feedback_requested.emit)
	_vu = _model.get_node("VuNeedle")
	_dial = _model.get_node("TuningMark")
	_reels.assign([_model.get_node("Supply"),_model.get_node("Takeup")])
	_fan = _model.get_node("FanHead")
	add_child(_coffee)
	_coffee.equip(_model.get_node("ShiftCup"))
	_blades = _fan.get_node("Blades")
	_drawer = _model.get_node("RightDrawer0")
	_lights()
	_collision()
	_red_grip = _hit(Vector3.ZERO,Vector3(.264,.091,.074),"red")
	_red_grip.collision_layer = 0
	_suspension.shader = preload("res://desk/raised_cord.gdshader")
	_suspension.set_shader_parameter("finish",WEAR)
	_phone("Red",1.0)
	_phone("Beige",-1.0)
	add_child(_dialer)
	_dialer.equip(_phones.beige.body)
	_dialer.digit_requested.connect(digit_requested.emit)
	_dialer.feedback_requested.connect(feedback_requested.emit)
	_dialer.close_requested.connect(close_requested.emit)
	sync({})
	_initialized = false

func _apply_materials(instance: MeshInstance3D) -> void:
	for i in instance.mesh.get_surface_count():
		var original: StandardMaterial3D = instance.mesh.surface_get_material(i)
		var key := original.resource_name
		if not _mats.has(key):
			var mat: StandardMaterial3D = original.duplicate()
			_mats[key] = mat
			# Constant UVs on moulded parts have zero derivatives. Anisotropic filtering
			# of the default white texture is undefined there on some GLES drivers.
			if key in ["Wood", "Atlas", "Meter", "Photo"]:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			match key:
				"Enamel", "Ink", "Rubber", "Gloss", "Metal", "Chrome":
					mat.albedo_texture = WEAR
					mat.roughness_texture = WEAR
					mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
					mat.roughness = minf(1.,mat.roughness*1.3+.065)
				"Wood":
					mat.albedo_texture = WALNUT
				"Atlas", "Meter":
					mat.albedo_texture = PRINTS
					mat.albedo_color = Color(.72,.72,.72) if key == "Atlas" else Color(.53,.49,.46)
				"Photo":
					mat.albedo_texture = PHOTO
					mat.albedo_color = Color(.83,.83,.83)
				"Brew":
					_mats[key] = _coffee.brew
				"DialPad":
					_mats[key] = _dialer.switches
				"DialWindow":
					_mats[key] = _dialer.lcd
				"DialCard":
					_mats[key] = _dialer.memo
				"RadioInk":
					_mats[key] = _vhf.ink
				"RadioGuide":
					_mats[key] = _vhf.legend
				"Terminal":
					_mats[key] = _display
				"Frequency":
					_mats[key] = _tuner
			if LEDs.has(key):
				mat.emission_enabled = true
				mat.emission = LEDs[key]
				if key == "Meter":
					mat.emission_texture = PRINTS
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				elif key != "Reflector":
					mat.albedo_color = LEDs[key].darkened(.58)
		instance.set_surface_override_material(i,_mats[key])

func _lights() -> void:
	_task = SpotLight3D.new()
	add_child(_task)
	_task.position = Vector3(-.896,1.141,-.079)
	_task.look_at(to_global(Vector3(-.67,.76,.109)))
	_task.light_color = Color("ffb866")
	_task.spot_range = 1.79
	_task.spot_attenuation = .87
	_task.spot_angle = 59.0
	_task.spot_angle_attenuation = .96
	_task.shadow_enabled = true
	_task.shadow_bias = .036
	_task.shadow_normal_bias = .46
	_task.shadow_blur = 1.35
	_spill = OmniLight3D.new()
	add_child(_spill)
	_spill.position = Vector3(0,1.053,.127)
	_spill.omni_range = .644
	_spill.light_specular = 0.
	_spill.light_color = Color("55ffa4")
	_spill.omni_attenuation = .86

func _hit(center: Vector3, size: Vector3, action := "", yaw := 0.) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = center
	body.rotation.y = yaw
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	if action:
		body.name = action.capitalize()
		body.set_meta("action",action)
	return body

func _collision() -> void:
	_hit(Vector3(0,.38,0),Vector3(2.65,.76,1.05))
	_hit(Vector3(0,1.019,-.202),Vector3(.434,.52,.467),"crt")
	_hit(Vector3(0,.805,.31),Vector3(.453,.088,.186),"crt")
	_hit(Vector3(-.484,.851,.278),Vector3(.273,.182,.235),"beige",.244)
	_hit(Vector3(.484,.851,.278),Vector3(.273,.182,.235),"red",-.244)
	_hit(Vector3(.724,.896,-.203),Vector3(.413,.28,.327),"radio",-.188)
	_hit(Vector3(-.5,.862,-.142),Vector3(.273,.209,.237),"tape",.128)
	_hit(Vector3(-.806,.789,.233),Vector3(.24,.061,.303),"directory",.154)
	_hit(Vector3(.831,.78,.266),Vector3(.224,.041,.29),"notes",-.169)
	_hit(Vector3(-.816,.866,-.119),Vector3(.269,.208,.068),"photo",.201)
	_hit(Vector3(1.121,1.022,-.23),Vector3(.364,.544,.32),"fan")
	_hit(Vector3(-.957,1.258,-.147),Vector3(.293,.239,.289),"lamp")
	_hit(Vector3(-1.146,.967,-.285),Vector3(.219,.414,.222),"lamp")
	_drawer_handle = _hit(Vector3(.986,.593,.49),Vector3(.555,.184,.074),"drawer")

func _phone(kind: String, side: float) -> void:
	var body: MeshInstance3D = _model.get_node(kind+"Body")
	var handset: MeshInstance3D = body.get_node(kind+"Set")
	var fixed_cord: MeshInstance3D = _model.get_node(kind+"Cord")
	var cable_yaw := Basis(Vector3.UP,-side*.244)
	var jack := body.position + cable_yaw * Vector3(side*.106,.031,.049)
	var lead := ReceiverLead.new(jack,side)
	add_child(lead)
	# A small pool of spill from the message lamp, masked by the cradle.
	var glow := OmniLight3D.new()
	body.add_child(glow)
	glow.position = cable_yaw * Vector3(.079,.119,.004)
	glow.omni_range = .162
	glow.omni_attenuation = 1.03
	glow.light_specular = .18
	glow.light_color = Color("ff5f23" if side > 0. else "ffad38")
	glow.visible = false
	_phones[kind.to_lower()] = {
		"body":body, "handset":handset, "side":side, "cord":fixed_cord,
		"lead":lead, "rest":handset.transform, "home":body.position,
		"plug":cable_yaw * Vector3(side*.135,-.027,0),
		"reach":.0,"arm":null,"lift":0.0, "led":_mats[kind+"Ring"], "glow":glow, "skew":0.0
	}

func sync(state: Dictionary) -> void:
	if state.get("dub_available",false):
		_load_dub()
		_dub.illuminate(state.get("power",true) and state.get("lamp",true),state.get("dub",{}))
	elif _dub!=null:
		dub_leave()
		_dub_case.collision_layer = 0
		_dub_case.queue_free()
		_dub.queue_free()
		_dub_case = null
		_dub = null
	if state.get("campaign",false):
		if _telemetry == null:
			_telemetry = load("res://desk/telemetry.gd").new()
			add_child(_telemetry)
			_telemetry.action_requested.connect(action_requested.emit)
			_telemetry.feedback_requested.connect(feedback_requested.emit)
			_telemetry.close_requested.connect(close_requested.emit)
		_telemetry.sync(state)
	elif _telemetry != null:
		_telemetry.leave()
		_telemetry.queue_free()
		_telemetry = null
	var missing := int(state.get("horror",0)) >= 2
	if _missing != missing:
		_missing = missing
		_mats.Photo.albedo_texture = LATE_PHOTO if missing else PHOTO
	_afterimage = state.get("afterimage",false)
	_lift_red = clampf(float(state.get("lift_red",0.)),0.,1.)
	var mains: bool = state.get("power",true)
	var lamp: bool = mains and state.get("lamp",true)
	if not _initialized or mains != _power or lamp != _lamp:
		_power = mains
		_lamp = lamp
		_set_power()
	var notes := "" if state.get("title",false) else str(state.get("notes",""))
	if _notepad==null and not notes.is_empty():
		_notepad = load("res://desk/pad.gd").new()
		add_child(_notepad)
	if _notepad!=null:
		_notepad.sync(notes,null if state.get("title",false) else state.get("context",{}).get("seen"))
	_coffee.sync(float(state.get("time",0.)),state.get("context",{}).get("seen",{}),_afterimage,_power)
	_spinning = _power and state.get("fan",true)
	_open = state.get("drawer",false)
	_hand = state.get("receiver","")
	_hands = state.get("hands",false)
	_sway = clampf(float(state.get("sway",0.)),0.,1.)
	_danger = clampf(float(state.get("danger",0.)),0.,1.)
	_quiet = state.get("silence",false)
	if _hands and _grip_script==null:
		# Cache the mesh before the first pickup without instancing either arm.
		_grip_script = load("res://desk/hand.gd")
	_dialer.connected(str(state.get("number","")) if _hand=="beige" else "")
	_reduce_flashes = state.get("reduced_flashes",false)
	var ring := str(state.get("ringing",""))
	if _ring != ring:
		_ring = ring
		_bell_time = 0.
	if _hand=="" and _ring=="" and _phones.beige.lift<=0. and _phones.beige.reach<=0.:
		_dialer.echo(state.get("echo_digits",""),int(state.get("echo_press",-1)),_reduce_flashes)
	else:
		_dialer.clear_echo()
	_display.write(str(state.get("screen","BELLWETHER     23:47:00\nNIGHT DISPATCH\n--------------------------\nTOWER ON  /  RIVER 2.1 m\n\nQUARRY CLOSED / BANK LOST\n\nFIRE TWO 154.3    SO 155.7\nMEDIC 3            EXT3103")))
	var playing: bool = state.get("tape_playing",false) or (_dub!=null and _dub.playing)
	if not _initialized or playing != _tape_playing:
		_tape_playing = playing
		_mats.TapeLed.emission_energy_multiplier = .79 if playing else 0.
	_radio_playing = state.get("radio_playing",false)
	var freq := str(state.get("frequency","155.7"))
	if freq != _frequency:
		_frequency = freq
		_tuner.write(freq)
		_next_angle = _vhf.tune(freq)
		_seek = .4 if _initialized else 0.
		if not _initialized:
			_dial_angle = _next_angle
			_dial.basis = Basis(RADIO_FACE,_dial_angle)
	if not _initialized:
		_running = 1. if _spinning else 0.
		_drawer.position.z = .273 if _open else -.01
		_drawer_handle.position.z = .5 + _drawer.position.z
		_initialized = true

func _set_power() -> void:
	_vhf.power(_power)
	_dialer.illumination(_lamp)
	_task.light_energy = .41 if _lamp else 0.
	_spill.light_energy = .045 if _power else .022
	_mats.Bulb.emission_energy_multiplier = 1.9 if _lamp else 0.
	_mats.Reflector.emission_energy_multiplier = .46 if _lamp else 0.
	_mats.RadioLed.emission_energy_multiplier = .54 if _power else .28
	_mats.SystemLed.emission_energy_multiplier = .61 if _power else .3
	_mats.Meter.emission_energy_multiplier = .46 if _power else .26
	_display.set_shader_parameter("brightness",1.0 if _power else .62)
	_tuner.set_shader_parameter("brightness",1.0 if _power else .5)

func _process(delta: float) -> void:
	_elapsed += delta
	if _knock!=null and _knock.visible:
		if _hands:
			_knock.advance(delta,_sway)
		else:
			_knock.leave()
	_running = move_toward(_running,1. if _spinning else 0.,delta*.83)
	_swing += _running*delta*.604
	if _running > 0.:
		_fan.rotation.y = -.31 + .585*sin(_swing)
		_blades.rotation.z -= _running*delta*12.47
	_coffee.drift(delta,_fan,_running)
	if _notepad!=null:
		_notepad.advance(delta)
	var destination := .273 if _open else -.01
	if not is_equal_approx(_drawer.position.z,destination):
		_drawer.position.z = move_toward(_drawer.position.z,destination,delta*.81)
		_drawer_handle.position.z = .5 + _drawer.position.z
	var blink := _power and not _reduce_flashes and fmod(_elapsed,2.79)<.173
	var disk: StandardMaterial3D = _mats.DiskLed
	if (disk.emission_energy_multiplier > 0.) != blink:
		disk.emission_energy_multiplier = .69 if blink else 0.
	_update_instruments(delta)
	_dialer.tick_echo(delta)
	for key in _phones:
		var phone: Dictionary = _phones[key]
		var picked: bool = key==_hand
		if _hands and picked and phone.arm==null:
			phone.arm = _grip_script.new()
			add_child(phone.arm)
		if not _hands:
			phone.reach = .0
		elif picked:
			if phone.lift>0.: phone.reach = 1.
			phone.reach = move_toward(phone.reach,1.,delta*6.2)
		elif phone.lift<=0.:
			phone.reach = move_toward(phone.reach,.0,delta*6.6)
		if _hands and phone.arm!=null:
			var dialing: bool = _dialer.focused and key=="beige"
			phone.arm.breathe(delta,phone.lift,0. if dialing else _sway,_danger,_quiet)
		var lifting: bool = picked and (not _hands or phone.reach>=1.)
		_animate_phone(phone, lifting, key==_ring,delta)
		if phone.arm!=null:
			phone.arm.grip(phone,get_viewport().get_camera_3d(),_coffee)

func _update_instruments(delta: float) -> void:
	_seek = maxf(0., _seek-delta)
	var signal_level := .25 + .019*sin(_elapsed*3.)
	if _radio_playing or _seek > 0.:
		signal_level = 1.03 + .39*sin(_elapsed*11.4) + .127*sin(_elapsed*43.)
	_chatter = lerpf(_chatter,signal_level,1.-exp(-15.*delta))
	_vu.basis = Basis(RADIO_FACE,.92-_chatter)
	_dial_angle = move_toward(_dial_angle,_next_angle,delta*6.7)
	_dial.basis = Basis(RADIO_FACE,_dial_angle)
	if _tape_playing:
		_reel_clock += delta*3.1
		for spindle in _reels:
			spindle.basis = Basis(TAPE_AXIS.normalized(),_reel_clock)

func _raised_red(p: Dictionary, picked: bool) -> Transform3D:
	# Retain the takeoff height during a pickup even if the story resets the cue.
	var rest: Transform3D = p.rest
	if not picked:
		_elevation = _lift_red
	elif p.lift>=1.:
		_elevation = 0.
	var active := not picked and _elevation>0.
	_red_grip.collision_layer = int(active)
	if _elevation<=0.:
		if p.cord.material_override:
			p.cord.material_override = null
		return rest
	var axis := Basis(Vector3.UP,-.244)
	var tilt := Basis(axis.z,-.214*_elevation)*Basis(axis.x,.095*_elevation)
	rest.basis = tilt*Basis(Vector3.UP,.081*_elevation)
	rest.origin += Vector3(.004,.120,-.008)*_elevation
	if active:
		_red_grip.transform = p.body.transform*rest*Transform3D(axis,Vector3.ZERO)
		if not p.cord.material_override:
			p.cord.material_override = _suspension
		_suspension.set_shader_parameter("pull",rest*p.plug-p.rest*p.plug+p.body.position-p.home)
	return rest

func _animate_phone(p: Dictionary, picked: bool, ringing: bool, delta: float) -> void:
	var buzz := false
	if ringing:
		var red := _ring == "red"
		_bell_time = fmod(_bell_time,5.65 if red else 6.)
		buzz = _bell_time < (1.25 if red else 1.32)
		_bell_time += delta
	var skewed: bool = _afterimage and p.side < 0.
	var ember := 0.
	if ringing:
		ember = .76 if _reduce_flashes else (1.5 if buzz else 0.)
	elif skewed and not picked:
		ember = .42 if _reduce_flashes else .44 + .31*sin(_elapsed*1.46)
	elif p.side<0.:
		ember = _dialer.echo_ember
	if not is_equal_approx(p.led.emission_energy_multiplier,ember):
		p.led.emission_energy_multiplier = ember
		p.glow.visible = ember > 0.
		p.glow.light_energy = ember*.027
	if buzz or p.body.position != p.home:
		p.body.position = p.home + Vector3(.00125*sin(_elapsed*95.),0,0) if buzz else p.home
	# Once the second desk has been seen, the earpiece rests on one cradle horn.
	# Pivot around the fixed cord jack so the cable stays attached. Manual pickup
	# still follows the usual path, and the handset settles back after replacement.
	if not skewed or p.lift >= 1.:
		p.skew = 0.
	elif not picked and p.lift <= 0.:
		p.skew = minf(1.,p.skew+delta*.34)
	var rest: Transform3D = p.rest
	if p.side>0. and (_lift_red>0. or _elevation>0. or _red_grip.collision_layer!=0):
		rest = _raised_red(p,picked or (_hands and _hand=="red"))
	if p.skew > 0.:
		var ease := smoothstep(0.,1.,p.skew)
		rest.basis = Basis(Vector3.UP,-.296*ease) * Basis(Vector3.BACK,.147*ease)
		rest.origin += p.plug - rest.basis*p.plug
	if not picked and p.lift <= 0.:
		if p.handset.transform != rest:
			p.handset.transform = rest
		return
	p.lift = move_toward(p.lift, 1. if picked else 0., delta*2.47*(1.23 if _hands else 1.))
	var camera := get_viewport().get_camera_3d()
	var handset: MeshInstance3D = p.handset
	var up: bool = p.lift > 0. and camera != null
	p.cord.visible = not up
	p.lead.visible = up
	if not up:
		handset.transform = rest
		return
	var near_right := camera.project_position(get_viewport().get_visible_rect().size*Vector2(.90,.745),.362)
	var basis := camera.global_basis * Basis(Vector3.BACK,-1.14) * Basis(Vector3.RIGHT,.4)
	if p.side < 0.:
		basis *= Basis(Vector3.UP,PI)
	if _dialer.focused and p.side<0.:
		near_right = camera.project_position(get_viewport().get_visible_rect().size*Vector2(1.164,.654),.231)
		basis = camera.global_basis*Basis(Vector3.BACK,-1.261)*Basis(Vector3.RIGHT,.338)*Basis(Vector3.UP,PI)
	if _hands:
		var side: float = p.side
		var pane := _dialer.focused and side<0.
		var offset := Vector2(-.186,.654) if pane else Vector2(.5+.349*side,.687)
		var depth := clampf(.2218/tan(deg_to_rad(camera.fov)*.5),.251,.48)
		near_right = camera.project_position(get_viewport().get_visible_rect().size*offset,.236 if pane else depth)
		basis = camera.global_basis*Basis(Vector3.BACK,-side*1.14)*Basis(Vector3.RIGHT,.451)
		if not pane and p.arm!=null:
			near_right += camera.global_basis*p.arm.offset
			basis = Basis(camera.global_basis.z,p.arm.tilt*side)*basis
		if not pane and camera.global_position.y<1.31:
			var cup := near_right+basis*Basis(Vector3.UP,-side*.244)*Vector3(.097*side,-.025,0)
			if absf(cup.z)<.59 and absf(cup.x)<1.384:
				near_right.y += maxf(0.,.82-cup.y)
	var t := smoothstep(0.,1.,p.lift)
	var move: Transform3D = p.body.global_transform * rest
	move = move.interpolate_with(Transform3D(basis,near_right),t)
	move.origin.y += (.119 if _hands else .224)*sin(PI*t)
	# A crouched player can reach over the right end of the desk. Raise the
	# receiver at the side of the mug instead of pushing the hand through it.
	if move.origin.x>.61 and move.origin.y<1.21:
		var clearance := _coffee.clear_by(move*Vector3(0.,.024,0.),.137)
		clearance = maxf(clearance,_coffee.clear_by(move*p.plug,.093))
		var yaw := Basis(Vector3.UP,-p.side*.244)
		for sign_x in [-1.,1.]:
			var cup: Vector3 = move*(yaw*Vector3(.094*sign_x,-.024,0.))
			clearance = maxf(clearance,_coffee.clear_by(cup,.055))
		move.origin.y += clearance
	handset.global_transform = move
	p.lead.stretch(to_local(handset.to_global(p.plug)),_coffee.rim)

func knock_enter(camera: Camera3D, center := Vector3.ZERO) -> void:
	if not _hands:
		return
	if _knock==null:
		_knock = load("res://desk/knock.gd").new()
		add_child(_knock)
	_knock.enter(camera,center,_sway)

func knock_tap() -> void:
	if _hands and _knock!=null:
		_knock.tap()

func knock_leave() -> void:
	if _knock!=null:
		_knock.leave()

func _load_dub() -> void:
	if _dub!=null:
		return
	_dub = load("res://desk/dub/transport.gd").new()
	add_child(_dub)
	_dub_case = _hit(Vector3(-.295,.801,.055),Vector3(.124,.098,.081),"dub",.168)
	_dub.marked.connect(dub_marked.emit)
	_dub.close_requested.connect(close_requested.emit)
	_dub.feedback_requested.connect(feedback_requested.emit)

func dub_enter(camera: Camera3D, memo: Dictionary, pad: bool, prefs: Dictionary) -> void:
	_load_dub()
	for reel in _reels: reel.visible = false
	_dub.enter(camera,memo,pad,prefs)

func dub_leave() -> void:
	if _dub!=null:
		_dub.leave()
		for reel in _reels: reel.visible = true

func dub_handle(event: InputEvent) -> bool:
	return _dub!=null and _dub.handle(event)

func dub_update(delta: float) -> void:
	if _dub!=null and _dub.focused:
		_dub.update(delta)

func prompt(id: String) -> String:
	if id=="dub" and _dub!=null: return "Review the Fir Bend cassette"
	return _telemetry.prompt() if _telemetry != null and id=="telemetry" else ""

func enter(camera: Camera3D) -> void:
	if _telemetry != null:
		_telemetry.enter(camera)

func leave() -> void:
	if _telemetry != null:
		_telemetry.leave()

func handle(event: InputEvent) -> bool:
	return _telemetry != null and _telemetry.handle(event)

func act(id: String) -> void:
	if id=="telemetry" and _telemetry != null:
		enter(get_viewport().get_camera_3d())

func dial_enter(camera: Camera3D, digits: String, controller := false) -> void:
	_dialer.reduced = _reduce_flashes
	_dialer.enter(camera,digits,controller)

func dial_update(digits: String) -> void:
	_dialer.update_digits(digits)

func dial_leave() -> void:
	_dialer.leave()

func dial_handle(event: InputEvent) -> bool:
	return _dialer.handle(event)

func radio_enter(camera: Camera3D, frequency: String, controller := false) -> void:
	_vhf.enter(camera,frequency,controller,_reduce_flashes)

func radio_leave() -> void:
	_vhf.leave()

func radio_handle(event: InputEvent) -> bool:
	return _vhf.handle(event)
