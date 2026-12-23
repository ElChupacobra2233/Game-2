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
const WEAR := preload("res://desk/bakelite.png")
const TOUCH := preload("res://desk/touch.png")
const FITTING := preload("res://desk/fitting.gdshader")
const FITTING_PRINT := preload("res://desk/fitting_print.gdshader")
# Grease, dust, hair lines, and how far the surface itself waves.
const SOIL := {
	"Enamel": Vector4(.8,1.,.55,.004),
	"Ink": Vector4(.5,.6,0.,0.),
	"Rubber": Vector4(.7,1.5,.15,0.),
	"Gloss": Vector4(.8,.5,.7,.004),
	"Metal": Vector4(.6,.9,.45,.002),
	"Chrome": Vector4(.8,.5,.8,.005),
	"Ceramic": Vector4(.55,.35,.35,.016),
	"Atlas": Vector4(.5,.5,.3,0.),
	"Meter": Vector4(.3,.4,.2,0.),
	"Photo": Vector4(.16,.8,.25,.0025),	# The glass, not the print.
}
const Display := preload("res://desk/terminal.gd")
const Stock := preload("res://world/stock.gd")
const Room := preload("res://world/room.gd")
const ReceiverLead := preload("res://desk/receiver_lead.gd")
const CapGroove := preload("res://desk/cap_groove.gd")
# An open receiver, as the operator sees it on the right. The left hand holds the
# other one as its mirror image. The way from the ear piece to the mouth piece,
# and where both of them look: at the face. So the palm is behind the handle, the
# fingers come round it from the far side, and the forearm rises from the corner
# below. Turned the other way it looks like a receiver held out to somebody else.
const HOLD_WAY := Vector3(-.50,-.80,.10)
const HOLD_FACE := Vector3(-.42,.42,.80)
const HOLD_AT := Vector2(.855,.62)
const RADIO_FACE := Vector3(-.047982,0.,.998848)
const IVORY_CASE := Vector3(.785,.85,.785)
const REACH_SPEED := 6.2 # Grip closes at the pickup click, 161 ms after input.
const SINGLE := [.028,.118,.197,.266,.327,.383,.436,.487,.538,.589,.640,.691,.742,.793,.844,.895,.946,.997,
	1.050,1.107,1.170,1.242,1.326,1.427,1.552,1.710,1.913]
const DRAWER_SHUT := -.01
const DRAWER_OPEN := .273
const DRAWER_FRONT := .537
const DRAWER_WIDTH := .555
const KNEE_CLEARANCE := preload("res://dispatcher.gd").BODY_RADIUS + .005

const LEDs := {
	"RedRing": Color("ff7424"), "BeigeRing": Color("ffc140"),
	"TapeLed": Color("ff4432"), "SystemLed": Color("61ff83"), "DiskLed": Color("f74b17"),
	"RadioLed": Color("ffbd43"), "Bulb": Color("ffd183"),
	"Reflector": Color("ffc871"), "Meter": Color("ffc772")
}

var _dialer := preload("res://desk/dial.gd").new()
var _vhf := preload("res://desk/vhf.gd").new()
var _telemetry
var _minute := -1
var _dub
var _dub_case: StaticBody3D
var _model: Node3D
var _mats := {}
var _display := Display.new()
var _tuner := Display.new(true)
var _fixture := preload("res://fixtures/lamp.gd").new()
var _task: SpotLight3D
var _drawer: MeshInstance3D
var _drawer_handle: StaticBody3D
var _drawer_speed := .0
var _drawer_limit := DRAWER_OPEN
var _timeline: Dictionary
var _vu: MeshInstance3D
var _dial: MeshInstance3D
var _reels: Array[MeshInstance3D] = []
var _tape_playing := false
var _radio_playing := false
var _frequency := ""
var _next_angle := .0
var _dial_angle := 0.
var _bell_time := 0.
var _once := false
var _reduce_flashes := false
var _afterimage := false
var _kit := preload("res://desk/kit.gd").new()
var _seek := 0.
var _tracking := -1.
var _start_angle := 0.
var _detent_time := .24
var _stow := .0
var _chatter := .0
var _coffee := preload("res://desk/cup.gd").new()
var _fan: MeshInstance3D
var _blades: MeshInstance3D
var held := preload("res://desk/held.gd").new()
var _phones := {}
var _power := true
var _lamp := false
var _missing := false
var _town := false
var _print_glass := preload("res://art/exchange_glass.gd").new()
var _spinning := true
var _running := 1.0
var _open := false
var _hand := ""
var _hands := false
var _grip_script: Script
var _knock
var _writer
var _field_view := false
var _sway := 0.
var _danger := 0.
var _quiet := false
var _ring := ""
var _ring_call := ""
var _covered := false
var _lift_red := 0.
var _fingers := 0.
var _elevation := 0.
var _suspension: ShaderMaterial
var _red_grip: StaticBody3D
var _receiver_shapes := {}
var _initialized := false
var _elapsed := 0.0
var _swing := 0.0

func _ready() -> void:
	_model = CONSOLE.instantiate()
	add_child(_model)
	_model.get_node("Keyboard").scale = Vector3.ONE*.859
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
	_kit.bind(_model,_reels)
	_fan = _model.get_node("FanHead")
	add_child(_coffee)
	_coffee.wood = _mats.get("Wood")
	_coffee.equip(_model.get_node("ShiftCup"))
	_blades = _fan.get_node("Blades")
	_drawer = _model.get_node("RightDrawer0")
	_lights()
	_collision()
	_red_grip = _hit(Vector3.ZERO,Vector3(.264,.091,.074),"red")
	_red_grip.collision_layer = 0
	_red_grip.get_child(0).shape = _receiver_shapes.red.shape
	_suspension = _mats.RedCable.duplicate()
	_phone("Red",1.0)
	_phone("Beige",-1.0)
	add_child(_dialer)
	_dialer.equip(_phones.beige.body,[_mats.IvoryResin,_mats.IvoryBed])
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
			# The importer forgets the tints of a part's first finish.
			mat.vertex_color_use_as_albedo = true
			_mats[key] = mat
			# Constant UVs on moulded parts have zero derivatives. Anisotropic filtering
			# of the default white texture is undefined there on some GLES drivers.
			if key in ["Atlas", "Meter", "Photo"]:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			match key:
				"Enamel", "Ink", "Rubber", "Gloss", "Metal", "Chrome":
					mat.albedo_texture = WEAR
					mat.roughness_texture = WEAR
					mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
					mat.roughness = minf(1.,mat.roughness*1.3+.065)
				"RedLacquer","RedCable","IvoryResin","IvoryCable","Case","CaseDark","RedBed","IvoryBed","Iron","Rim":
					var resin := ShaderMaterial.new()
					resin.shader = preload("res://desk/lacquer.gdshader")
					resin.set_shader_parameter("wear",preload("res://desk/lacquer.png"))
					resin.set_shader_parameter("touch",TOUCH)
					resin.set_shader_parameter("red",key.begins_with("Red"))
					resin.set_shader_parameter("lead",key.ends_with("Cable"))
					resin.set_shader_parameter("computer",key.begins_with("Case"))
					resin.set_shader_parameter("brown",key=="CaseDark")
					resin.set_shader_parameter("bed",key.ends_with("Bed"))
					resin.set_shader_parameter("iron",key in ["Iron","Rim"])
					resin.set_shader_parameter("rim",key=="Rim")
					if key=="RedLacquer": resin.set_shader_parameter("beside",1.)
					_mats[key] = resin
				"RedKeys","Keytops":
					var keys := ShaderMaterial.new()
					keys.shader = preload("res://desk/keytops.gdshader")
					keys.set_shader_parameter("logos",PRINTS)
					keys.set_shader_parameter("red",key=="RedKeys")
					keys.set_shader_parameter("wear",preload("res://desk/lacquer.png"))
					keys.set_shader_parameter("touch",TOUCH)
					_mats[key] = keys
				"Sheet":
					var sheet := ShaderMaterial.new()
					sheet.shader = preload("res://desk/paper.gdshader")
					sheet.set_shader_parameter("ink",PRINTS)
					sheet.set_shader_parameter("rag",preload("res://art/rag.png"))
					sheet.set_shader_parameter("crumple",preload("res://desk/crumple.png"))
					sheet.set_shader_parameter("touch",TOUCH)
					_mats[key] = sheet
				"Atlas", "Meter":
					mat.albedo_texture = PRINTS
					mat.albedo_color = Color(.72,.72,.72) if key == "Atlas" else Color(.53,.49,.46)
				"Photo":
					mat.albedo_texture = PHOTO
					mat.roughness = .62
					mat.next_pass = _print_glass
					mat.albedo_color = Color(.83,.83,.83)
				"Ceramic":
					mat.albedo_texture = preload("res://desk/cherries.png")
					mat.albedo_color = Color(.779,.762,.731)
					mat.roughness_texture = mat.albedo_texture
					mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
					mat.roughness = .62
				"Brew":
					_mats[key] = _coffee.brew
				"DialPad":
					_mats[key] = _dialer.switches
				"DialWindow":
					_mats[key] = _dialer.lcd
				"DialCard":
					_mats[key] = _dialer.memo
				"KitWindow":
					_mats[key] = _kit.window
				"KitDoor":
					_mats[key] = _kit.lid
				"RadioInk":
					_mats[key] = _vhf.ink
				"RadioGuide":
					_mats[key] = _vhf.legend
				"LevelGlass":
					var glass := ShaderMaterial.new()
					glass.shader = preload("res://desk/level_glass.gdshader")
					_mats[key] = glass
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
				elif key == "TapeLed":
					# Smoke tint keeps an unpowered lens dark below the task lamp.
					mat.albedo_color = Color("3d0b0b")
					mat.roughness = .59
					mat.metallic_specular = .15
				elif key != "Reflector":
					mat.albedo_color = LEDs[key].darkened(.58)
			if Stock.takes(_mats[key]):
				_mats[key] = Stock.from(_mats[key])
				if SOIL.has(key):
					_mats[key].shader = FITTING_PRINT if key in ["Atlas","Meter","Photo"] else FITTING
					_mats[key].set_shader_parameter("touch",TOUCH)
					_mats[key].set_shader_parameter("soil",SOIL[key])
		instance.set_surface_override_material(i,_mats[key])
		if key=="Wood":
			_mats[key]=preload("res://duty/oak.gd").replace(instance,i)

func _lights() -> void:
	add_child(_fixture)
	_fixture.lamp.position = Vector3(.691,.7602,-.14)
	_fixture.mic.position = Vector3(-.038,.7602,-.072)
	_task = _fixture.task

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
	_hit(Vector3(-.526,.948,-.305),Vector3(.327,.376,.317),"crt",.59)
	_hit(Vector3(-.393,.788,-.033),Vector3(.352,.061,.135),"crt",.304)
	_phone_hit("beige",Vector3(-.686,.7605,-.078),.851,IVORY_CASE)
	_phone_hit("red",Vector3(.314,.7605,.349),-.632,Vector3.ONE)
	_hit(Vector3(-.035,.819,-.318),Vector3(.393,.119,.328),"radio",-.048)
	_hit(Vector3(-.038,.858,-.072),Vector3(.106,.205,.096),"radio")
	_hit(Vector3(.373,.826,-.168),Vector3(.266,.132,.224),"tape",-.128)
	_hit(Vector3(-.987,.787,.214),Vector3(.228,.058,.298),"directory",.06)
	_hit(Vector3(1.084,.863,-.326),Vector3(.269,.208,.068),"photo",-.46)
	_hit(Vector3(-1.143,1.022,-.258),Vector3(.364,.544,.32),"fan",.188)
	_hit(Vector3(.49,1.138,-.144),Vector3(.211,.203,.216),"lamp")
	_hit(Vector3(.691,.831,-.14),Vector3(.203,.148,.203),"lamp")
	# Follow the two hinged rails in tools/fixtures/lamp.py. Keep the
	# open triangle between them available to look through.
	var pivots := PackedVector3Array([
		Vector3(-.014,.075,.0),Vector3(.076,.298,-.014),Vector3(-.1074,.4012,-.0118)
	])
	for i in 2:
		var rail := pivots[i+1]-pivots[i]
		var center: Vector3 = _fixture.lamp.position+pivots[i]+rail*.5
		var arm := _hit(center,Vector3(.036,rail.length()+.024,.036),"lamp")
		arm.basis = Basis(Quaternion(Vector3.UP,rail.normalized()))
	# The front includes the bow. The box reaches back beneath the work
	# surface even when the tray is fully extended.
	_drawer_handle = _hit(Vector3(.986,.593,.49),Vector3(DRAWER_WIDTH,.184,.30),"drawer")
	_drawer_handle.get_child(0).position.z = DRAWER_FRONT-.5-.15

func _set_tray(z: float) -> void:
	_drawer.position.z = z
	_drawer_handle.position.z = .5 + z

func _drawer_sync(state: Dictionary, restored: bool) -> void:
	_open = state.get("drawer",false)
	_drawer_limit = DRAWER_OPEN
	var feet: Vector3 = state.get("operator_position",Vector3.INF)
	var gap := maxf(0.,absf(feet.x-_drawer_handle.position.x)-DRAWER_WIDTH*.5)
	if gap < KNEE_CLEARANCE and feet.z>0.:
		# A round knee sweeps around the outer corner. Leave a few mm of
		# air so the moving handle cannot push the player away from the desk.
		var front := feet.z - sqrt(KNEE_CLEARANCE*KNEE_CLEARANCE-gap*gap)
		_drawer_limit = clampf(front-DRAWER_FRONT,DRAWER_SHUT,DRAWER_OPEN)
	if restored or not _initialized or _drawer.position.z>_drawer_limit+.00001:
		_drawer_speed = 0.
		_set_tray(_drawer_limit if _open else DRAWER_SHUT)

func _slide_drawer(delta: float) -> void:
	var destination := _drawer_limit if _open else DRAWER_SHUT
	var gap := destination - _drawer.position.z
	if absf(gap)<.00001:
		_drawer_speed = .0
		return
	# The steel runners have to brake over the remaining travel. Reversing
	# mid-pull keeps the tray's momentum until the operator catches it.
	const ACCELERATION := 13.
	var desired := signf(gap)*minf(1.12,sqrt(2.*ACCELERATION*absf(gap)))
	_drawer_speed = move_toward(_drawer_speed,desired,ACCELERATION*delta)
	var at := clampf(_drawer.position.z+_drawer_speed*delta,DRAWER_SHUT,_drawer_limit)
	if at==DRAWER_SHUT or at==_drawer_limit: _drawer_speed = 0.
	_set_tray(at)

func _phone_hit(id: String, center: Vector3, yaw: float, size: Vector3) -> void:
	# The seated line of sight to the logger grazes the left earpiece.
	# Keep its actual rolled shoulder separate from the sloping keypad.
	var body := _hit(center,Vector3.ONE,id,yaw)
	var base := ConvexPolygonShape3D.new()
	var grip := ConvexPolygonShape3D.new()
	var footprint := PackedVector3Array()
	var arch := PackedVector3Array()
	# Only the scarlet set has the longer, steeper front casting.
	var front := .131 if id=="red" else .106
	var span := .095 if id=="red" else .093
	for sign_x in [-1.,1.]:
		var side := size*Vector3(sign_x,1.,1.)
		for pt in [
			Vector3(span,.001,-.109), Vector3(span,.001,front),
			Vector3(span,.031,-.109), Vector3(span,.031,front),
			Vector3(.085,.047,.105), Vector3(.069,.064,.083),
			Vector3(.073,.094,.004), Vector3(.057,.101,-.021),
			Vector3(.054,.101,-.107), Vector3(.086,.051,-.103)
		]:
			footprint.append(pt*side)
		# The origins of both ear caps are 94 mm from the centre.
		for sign_z in [-1.,1.]:
			var radial := size.x*Vector3(sign_x,1.,sign_z)
			for pt in [
				Vector3(.02,.041,.019),Vector3(.048,.036,.023),
				Vector3(.069,.029,.026),Vector3(.094,.018,.031),
				Vector3(.121,.010,.022),Vector3(.133,-.009,.011),
				Vector3(.127,-.038,.019),Vector3(.094,-.052,.034),
				Vector3(.07,-.047,.026),Vector3(.094,-.024,.039)
			]:
				arch.append(pt*radial)
	base.points = footprint
	body.get_child(0).shape = base
	grip.points = arch
	var held := CollisionShape3D.new()
	held.shape = grip
	held.position = size*Vector3(.0,.106,-.069)
	body.add_child(held)
	_receiver_shapes[id] = held

func _phone(kind: String, side: float) -> void:
	var body: MeshInstance3D = _model.get_node(kind+"Body")
	var handset: MeshInstance3D = body.get_node(kind+"Set")
	var hook: MeshInstance3D = body.get_node(kind+"Hook")
	var fixed_cord: MeshInstance3D = _model.get_node(kind+"Cord")
	# The projected contact follows the winding whether real-time
	# shadows are enabled or not. An 8 mm coil aliases in the room map.
	fixed_cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cable_yaw := Basis(Vector3.UP,-.632 if side>0. else .851)
	# Both receivers lie with the ear piece towards the middle of the desk, where
	# the thumb of the hand that takes them comes down. So the red one is turned
	# round on its set.
	var axis := cable_yaw*Basis(Vector3.UP,PI) if side>0. else cable_yaw
	var plug := axis * Vector3(-.138,-.027,0.)
	var hull: CollisionShape3D = _receiver_shapes[kind.to_lower()]
	if side<0.:
		body.scale = IVORY_CASE
		fixed_cord.scale = body.scale
		# Only the cabinet is deeper vertically. Compensate at the plug
		# so the shorter receiver is rigid from the first frame onwards.
		var socket := handset.transform * plug
		handset.scale.y = body.scale.x/body.scale.y
		handset.position = socket-handset.basis*plug
		hull.position.y = body.scale.y*handset.position.y
	var jack := body.position + body.basis * cable_yaw * ReceiverLead.head(side>0.)
	var lead := ReceiverLead.new(jack,side,body.basis*cable_yaw)
	add_child(lead)
	add_child(lead.shade)
	# A small pool of spill from the message lamp, masked by the cradle.
	var glow := OmniLight3D.new()
	body.add_child(glow)
	glow.position = cable_yaw * Vector3(.062,.098,-.003)
	glow.omni_range = .162
	glow.omni_attenuation = 1.03
	glow.light_specular = .18
	glow.light_color = Color("ff5f23" if side > 0. else "ffad38")
	glow.add_to_group(Room.LIVE)
	glow.visible = false
	var groove := CapGroove.new()
	handset.add_child(groove)
	groove.fit(cable_yaw,_mats.RedLacquer if side>0. else _mats.IvoryResin,handset.layers)
	_phones[kind.to_lower()] = {
		"groove":groove,"hook":hook,"closed":hook.position,"body":body, "handset":handset, "hull":hull, "side":side, "cord":fixed_cord,
		"lead":lead, "rest":handset.transform, "home":body.position,
		"axis":axis, "plug":plug, "casting":body.scale.x,
		"seat":.0,"reach":.0,"arm":null,"clasp":.0,"lift":0.0,"about":Vector3.ZERO, "led":_mats[kind+"Ring"], "glow":glow, "skew":0.0
	}
	if side>0.:
		add_child(held)
		held.bind(handset,axis)

func sync(state: Dictionary) -> void:
	held.soft = state.get("focus",true)
	# On a hurried clock the tube and the gauges follow by the minute.
	var minute := int(float(state.get("time",0.))/60.)
	var follows: bool = not state.get("hurried",false) or minute!=_minute
	_minute = minute
	if state.get("dub_available",false):
		_load_dub()
		_dub.illuminate((state.get("power",true) or state.get("lamp_held",false)) and state.get("lamp",true),state.get("dub",{}))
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
		if follows: _telemetry.sync(state)
	elif _telemetry != null:
		_telemetry.leave()
		_telemetry.queue_free()
		_telemetry = null
	var town: bool = state.has("place")
	if town!=_town:
		# In the new night nobody has left a tape of instructions.
		_town = town
		_mats["Atlas"].set_shader_parameter("instead",545./2048. if town else 0.)
	var missing := int(state.get("horror",0)) >= 2
	if _missing != missing:
		_missing = missing
		_mats.Photo.albedo_texture = LATE_PHOTO if missing else PHOTO
	_afterimage = state.get("afterimage",false)
	_lift_red = clampf(float(state.get("lift_red",0.)),0.,1.)
	var fingers := clampf(float(state.get("fingers",0.)),0.,1.)
	if _fingers != fingers:
		_fingers = fingers
		_mats.RedLacquer.set_shader_parameter("wet",fingers)
	var mains: bool = state.get("power",true)
	# In the night that leaves the station the lamp hangs on the battery as well.
	var lamp: bool = (mains or state.get("lamp_held",false)) and state.get("lamp",true)
	_print_glass.sync(state)
	if not _initialized or mains != _power or lamp != _lamp:
		_power = mains
		_lamp = lamp
		_set_power()
	_coffee.sync(float(state.get("time",0.)),state.get("context",{}).get("seen",{}),_afterimage,_power)
	_spinning = _power and state.get("fan",true)
	# Director memory is replaced on a load or return to title. An ordinary
	# clue updates the same dictionary and must not interrupt a gesture.
	var restored := state.has("director_memory") and not is_same(state.director_memory,_timeline)
	if restored: _timeline = state.director_memory
	_drawer_sync(state,restored)
	if _field_view and not state.get("field_view",false):
		write(Vector3.ZERO,false,false)
	_field_view = state.get("field_view",false)
	_hand = state.get("receiver","")
	_hands = state.get("hands",false)
	_sway = clampf(float(state.get("sway",0.)),0.,1.)
	_danger = clampf(float(state.get("danger",0.)),0.,1.)
	_quiet = state.get("silence",false)
	if _hands and _grip_script==null:
		# Cache the mesh before the first pickup without instancing either arm.
		_grip_script = load("res://desk/hand.gd")
	_dialer.show_hands(_hands,_sway)
	_vhf.styling(_hands and _sway>0.)
	# The one that rings only once has a number to show for it.
	_once = state.get("ring_once",false)
	_dialer.connected(str(state.get("number","")) if _hand=="beige" else str(state.get("caller","")))
	_reduce_flashes = state.get("reduced_flashes",false)
	var ring := str(state.get("ringing",""))
	# The bell starts again for each new call on the red line (sound.gd).
	var call := str(state.get("pending_red","")) if ring=="red" else ""
	var covered: bool = call!="" and state.get("covered",false)
	var again: bool = call!=_ring_call or (_covered and not covered)
	_ring_call = call
	_covered = covered
	if _ring != ring or again or restored:
		_ring = ring
		_bell_time = float(state.get("ring_age",0.))
	if restored:
		_receivers(.0,true)
	if _hand=="" and _ring=="" and _phones.beige.lift<=0. and _phones.beige.reach<=0.:
		_dialer.echo(state.get("echo_digits",""),int(state.get("echo_press",-1)),_reduce_flashes)
	else:
		_dialer.clear_echo()
	if follows: _display.write(str(state.get("screen","BELLWETHER     23:47:00\nNIGHT DISPATCH\n--------------------------\nTOWER ON  /  RIVER 2.1 m\n\nQUARRY CLOSED / BANK LOST\n\nFIRE TWO 154.3    SO 155.7\nMEDIC 3            EXT3103")),_field_view)
	var ordinary: bool = state.get("kit_playing",state.get("tape_playing",false))
	var playing: bool = ordinary or (_dub!=null and _dub.playing)
	_kit.sync(ordinary,str(state.get("kit_cue","")),_reduce_flashes)
	if not _initialized or playing != _tape_playing:
		_tape_playing = playing
		_mats.TapeLed.emission_energy_multiplier = 1.36 if playing else 0.
	_radio_playing = state.get("radio_playing",false)
	_fixture.ptt(_radio_playing)
	var freq := str(state.get("frequency","155.7"))
	if freq != _frequency:
		_frequency = freq
		_tuner.write(freq)
		_next_angle = _vhf.tune(freq)
		_start_angle = _dial_angle
		_detent_time = .142+absf(_next_angle-_start_angle)*.045
		_seek = _detent_time if _initialized else .0
		if not _initialized:
			_dial_angle = _next_angle
			_dial.basis = Basis(RADIO_FACE,_dial_angle)
	if not _initialized:
		_running = 1. if _spinning else 0.
		_initialized = true

func _set_power() -> void:
	_mats.LevelGlass.set_shader_parameter("brightness",.79 if _power else .39)
	_vhf.power(_power)
	_dialer.illumination(_lamp)
	_fixture.power(_lamp)
	_mats.RadioLed.emission_energy_multiplier = .54 if _power else .28
	_mats.SystemLed.emission_energy_multiplier = .61 if _power else .3
	_mats.Meter.emission_energy_multiplier = .46 if _power else .26
	# Screen and tuner run on the battery and do not know that the mains are out.
	_display.set_shader_parameter("brightness",1.)
	_tuner.set_shader_parameter("brightness",1.)
	Room.terminal(1.)

func _process(delta: float) -> void:
	_elapsed += delta
	if _writer!=null and _writer.visible:
		_writer.advance(delta,_hands,_sway)
	if _knock!=null and _knock.visible:
		if _hands:
			_knock.advance(delta,_sway)
		else:
			_knock.leave()
	_running = move_toward(_running,1. if _spinning else 0.,delta*.83)
	_swing += _running*delta*.604
	if _running > 0.:
		_fan.rotation.y = .905 + .585*sin(_swing)
		_blades.rotation.z -= _running*delta*12.47
	_coffee.drift(delta,_fan,_running)
	_slide_drawer(delta)
	var blink := _power and not _reduce_flashes and fmod(_elapsed,2.79)<.173
	var disk: Stock = _mats.DiskLed
	if (disk.emission_energy_multiplier > 0.) != blink:
		disk.emission_energy_multiplier = .69 if blink else 0.
	_update_instruments(delta)
	_dialer.tick_echo(delta)
	# Away from the desk the open receiver leaves the view for the cheek.
	var eye := get_viewport().get_camera_3d()
	var south := eye!=null and eye.global_basis.z.z<(-.25 if held.shown>0. else -.5)
	if held.staged or held.shown<=0.: held.lend(_phones.beige.lift>=1. and not held.staged)
	var open: bool = _phones["beige" if held.local else "red"].lift>=1.
	held.follow(eye,held.staged or (south and open and not _field_view),_sway,delta)
	_receivers(delta)

func _receivers(delta: float, restored := false) -> void:
	for key in _phones:
		var phone: Dictionary = _phones[key]
		var picked: bool = key==_hand
		if restored:
			# Rebuild the pose from the saved line. No release, pickup
			# or spring rebound from the discarded shift belongs here.
			phone.lift = 1. if picked else 0.
			phone.reach = .0
			phone.seat = .0
			phone.skew = 1. if key=="beige" and not picked and _afterimage else 0.
			phone.cord.visible = true
			phone.lead.visible = false
			phone.lead.on_hook()
			if phone.arm!=null: phone.arm.reset()
		if _hands and picked and phone.arm==null:
			phone.arm = _grip_script.new()
			add_child(phone.arm)
			phone.arm.fit(phone.casting)
		var reaching := 0.
		if not _hands:
			phone.reach = .0
		elif picked:
			if phone.lift>0.: phone.reach = 1.
			# Only the time left after the fingers close can move the set.
			reaching = minf(delta,(1.-phone.reach)/REACH_SPEED)
			phone.reach = move_toward(phone.reach,1.,delta*REACH_SPEED)
		elif phone.lift<=0.:
			phone.reach = move_toward(phone.reach,.0,delta*6.6)
		if _hands and phone.arm!=null:
			var dialing: bool = _dialer.focused and key=="beige"
			phone.arm.breathe(delta,phone.lift,0. if dialing else _sway,_danger,_quiet)
		var lifting: bool = picked and (not _hands or phone.reach>=1.)
		_animate_phone(phone,lifting,key==_ring,delta,reaching)
		_plungers(phone)
		if phone.arm!=null:
			phone.arm.grip(phone,get_viewport().get_camera_3d(),_coffee)
			if _field_view or (_writer!=null and _writer.visible):
				phone.arm.visible = false
			var clasp := smoothstep(.76,.995,phone.reach) if phone.arm.visible else .0
			if clasp>0. or phone.clasp>0.:
				var finish: ShaderMaterial = _mats.RedLacquer if phone.side>0. else _mats.IvoryResin
				phone.arm.contact(finish,clasp)
				phone.clasp = clasp

func _update_instruments(delta: float) -> void:
	_seek = maxf(0., _seek-delta)
	var signal_level := .25 + .019*sin(_elapsed*3.)
	if _radio_playing or _seek > 0.:
		signal_level = 1.03 + .39*sin(_elapsed*11.4) + .127*sin(_elapsed*43.)
	_chatter = lerpf(_chatter,signal_level,1.-exp(-15.*delta))
	_vu.basis = Basis(Vector3.UP,.92-_chatter)
	_mats.LevelGlass.set_shader_parameter("signal_level",1.97+_chatter*1.49)
	# One damped torsion cycle per channel. A new detent always starts
	# at the last visible angle, even on a very quick reversal.
	var progress := 1. - _seek/_detent_time
	var noise := .0
	if _seek>.0 and _sway>.0:
		var spring := 1.-exp(-6.91*progress)*(cos(8.43*progress)+.82*sin(8.43*progress))
		_dial_angle = lerpf(_start_angle,_next_angle,spring)
		noise = sin(sqrt(progress)*PI)
	else:
		_dial_angle = _next_angle
	if _reduce_flashes:
		noise = .0
	if _tracking!=noise:
		_tracking = noise
		_tuner.set_shader_parameter("tracking",noise)
		_mats.LevelGlass.set_shader_parameter("tracking",noise)
	_dial.basis = Basis(RADIO_FACE,_dial_angle+_vhf.preview)
	var stowed := 1. if _vhf.focused else .0
	if _stow!=stowed:
		_stow = move_toward(_stow,stowed,delta*5.32) if _sway>.0 else stowed
		_fixture.stow(smoothstep(.0,1.,_stow))
	_kit.advance(delta)

func kit_reset() -> void:
	_kit.reset()
	_tape_playing = false
	_mats.TapeLed.emission_energy_multiplier = .0

func kit_rewind() -> void:
	_kit.rewind()

func _plungers(phone: Dictionary) -> void:
	# The hook is spring-loaded. Its travel depends on the actual gap
	# beneath the grip, including an abandoned pickup or a rising red line.
	var cap: MeshInstance3D = phone.handset
	var home: Transform3D = phone.rest
	var clearance := clampf(cap.position.y-home.origin.y,.0,.0086)
	var height := maxf(clearance,.0086*smoothstep(.12,.26,phone.lift))
	var stop: Vector3 = phone.closed
	var hook: MeshInstance3D = phone.hook
	if absf(hook.position.y-(stop.y+height))>.000001:
		hook.position = stop+Vector3.UP*height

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
	var axis: Basis = p.axis
	var tilt := Basis(axis.z,.214*_elevation)*Basis(axis.x,.095*_elevation)
	rest.basis = tilt*Basis(Vector3.UP,.081*_elevation)
	rest.origin += Vector3(.004,.120,-.008)*_elevation
	if active:
		_red_grip.transform = p.body.transform*rest*Transform3D(axis,Vector3.ZERO)
		if not p.cord.material_override:
			p.cord.material_override = _suspension
		_suspension.set_shader_parameter("pull",rest*p.plug-p.rest*p.plug)
	return rest

# The known stroke times come from tools/audio/field.py. Two unequal bells
# flex the outer shell in opposite directions. The previous strike leaves
# a small residual displacement in the rubber feet.
static func _striker(red: bool, elapsed: float) -> float:
	var age := elapsed-(.18 if red else .028)
	if age<.0:
		return .0
	var period := .112 if red else .051
	var first := mini(floori(age/period),8 if red else 24)
	var kick := .0
	for i in range(maxi(0,first-1),first+1):
		var a := age-i*period
		var b := a-(.049 if red else .025)
		var gain := .73 if red and i%3==2 else 1.
		kick += gain*exp(-47.*a)*cos(138.*a)
		if b>=.0:
			kick -= gain*.83*exp(-47.*b)*cos(138.*b)
	return kick

## The pairs of beige_once.ogg, which gather speed and run down.
static func _single(elapsed: float) -> float:
	var last := SINGLE.bsearch(elapsed,false)-1
	var kick := .0
	for i in range(maxi(0,last-1),last+1):
		var a: float = elapsed-SINGLE[i]
		kick += minf(1.,.3+.095*(SINGLE.size()-1-i))*exp(-47.*a)*cos(138.*a)
	return kick

static func _cant(p: Dictionary, turn: Basis) -> Transform3D:
	# Rotate in physical space so the cabinet scale cannot shear the grip.
	var rest: Transform3D = p.rest
	var anchor: Vector3 = rest*p.plug
	var cabinet: Basis = p.body.basis
	rest.basis = cabinet.inverse()*turn*cabinet*rest.basis
	rest.origin = anchor-rest.basis*p.plug
	return rest

static func _table_rise(point: Vector3, minimum: float) -> float:
	# Fade the support past the edge. A hard cutoff here can jerk the
	# mouthpiece up or down several centimetres during a head turn.
	var top := 1.-smoothstep(.59,.79,absf(point.z))
	return maxf(.0,minimum-point.y)*top*(1.-smoothstep(1.384,1.56,absf(point.x)))

func _animate_phone(p: Dictionary, picked: bool, ringing: bool, delta: float, reaching := .0) -> void:
	var buzz := false
	var impulse := .0
	if ringing:
		var red := _ring == "red"
		if not _once: _bell_time = fmod(_bell_time,5.65 if red else 6.)
		buzz = _bell_time < (1.25 if red else 2.05 if _once else 1.32)
		if buzz and not _reduce_flashes and _sway>.0:
			impulse = (_single(_bell_time) if _once else _striker(red,_bell_time))*_sway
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
		p.body.position = p.home + (p.axis as Basis).x*(.00054*impulse)
		p.cord.position = p.body.position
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
		rest = _cant(p,Basis(Vector3.UP,-.296*ease) * Basis(Vector3.BACK,.147*ease))
	p.seat = maxf(.0,p.seat-delta)
	if not picked and p.lift<=.0 and p.skew<=.0 and (p.side<0. or _elevation<=.0):
		var bounce := .0
		if p.seat>.0:
			var age: float = .151-p.seat
			bounce = .014*_sway*absf(sin(84.*age))*exp(-31.*age)
		# Lift one cap about the attached plug, never breaking contact
		# between the handset socket and the last turn on the desk.
		if impulse!=.0 or bounce>.0:
			var axis: Basis = p.axis
			var cant := bounce+.0049*absf(impulse)
			rest = _cant(p,Basis(axis.z,cant)*Basis(Vector3.UP,.0044*impulse))
	var hull: CollisionShape3D = p.hull
	var away: bool = picked or p.lift>0. or (p.side>0. and _elevation>0.)
	var reissued := hull.disabled and not away
	if hull.disabled!=away:
		hull.disabled = away
	if not picked and p.lift <= 0.:
		if p.side<0. and (reissued or (p.handset.transform!=rest and impulse==.0 and p.seat<=.0)):
			var axis: Basis = p.axis
			var angle: Basis = axis.inverse()*p.body.basis*rest.basis*axis
			hull.transform = Transform3D(angle.orthonormalized(),p.body.scale*(axis.inverse()*rest.origin))
		if p.handset.transform != rest:
			p.handset.transform = rest
		return
	var prior := smoothstep(0.,1.,p.lift)
	p.lift = move_toward(p.lift, 1. if picked else 0., (delta-reaching)*2.47*(1.23 if _hands else 1.))
	var camera := get_viewport().get_camera_3d()
	var handset: MeshInstance3D = p.handset
	var up: bool = p.lift > 0. and camera != null
	p.cord.visible = not up
	p.lead.visible = up
	p.groove.visible = up
	if not up:
		(_mats.RedLacquer if p.side>0. else _mats.IvoryResin).set_shader_parameter("aloft",0.)
		p.lead.on_hook()
		if _hands and not picked:
			p.seat = .151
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
		# In a picture narrower than 16:9 it keeps its place before the lens, or
		# it would cover the lamp and the terminal, but it stays in the picture.
		var picture := get_viewport().get_visible_rect().size
		var out := clampf(.5+(HOLD_AT.x-.5)*16./9.*picture.y/picture.x,HOLD_AT.x,.89)
		var offset := Vector2(out if side>0. else 1.-out,HOLD_AT.y)
		if pane: offset = Vector2(-.186,.654)
		var depth := clampf(.2218/tan(deg_to_rad(camera.fov)*.5),.251,.48)
		near_right = camera.project_position(picture*offset,.236 if pane else depth)
		if pane:
			basis = camera.global_basis*Basis(Vector3.BACK,1.14)*Basis(Vector3.RIGHT,.451)
		else:
			basis = camera.global_basis*_at_ear(side)
			if p.arm!=null:
				near_right += camera.global_basis*p.arm.offset
				basis = Basis(camera.global_basis.z,p.arm.tilt*side)*basis
	if (p.side<0.)==held.local: near_right -= camera.global_basis.y*.43*smoothstep(0.,1.,held.shown)
	if _field_view or (_writer!=null and _writer.visible):
		# Cradle a live call against the shoulder while drawing on the survey.
		near_right = camera.global_position+Vector3(.485 if p.side>0. else -.42,-.103,-.067)
	# Keep the lifted grip aligned with the original wrist pose, regardless
	# of how the instrument is turned on the desk.
	if not _hands or (_dialer.focused and p.side<0.):
		basis = basis*Basis(Vector3.UP,-p.side*.244)
		if p.side>0.: basis = basis*Basis(Vector3.UP,PI)
	basis = (basis*(p.axis as Basis).inverse()).scaled(Vector3.ONE*p.casting)
	var t := smoothstep(0.,1.,p.lift)
	var move: Transform3D = p.body.global_transform * rest
	move.origin = move.origin.lerp(near_right,t)
	if t>=1.:
		move.basis=basis
	elif t>.0:
		# Continue from the last actual pose. Resolving a new shortest arc
		# from the cradle each frame flips sides when the operator turns.
		if _hands and p.arm!=null and not (_dialer.focused and p.side<0.):
			move.basis = p.arm.bring(p,handset.global_basis,basis if picked else move.basis,prior,picked)
		else:
			var fraction:float = (t-prior)/maxf(1.-prior,.0000001) if picked else (prior-t)/maxf(prior,.0000001)
			var end:=Transform3D(basis,near_right) if picked else move
			move.basis=handset.global_transform.interpolate_with(end,clampf(fraction,.0,1.)).basis
	move.origin.y += (.119 if _hands else .224)*sin(PI*t)
	if move.origin.y<.98 and not _field_view:
		# Both ear caps and the jack must clear the worktop even if the
		# operator has disabled hands in accessibility settings.
		var rise := _table_rise(move*p.plug,.785)
		for sign_x in [-1.,1.]:
			var cup: Vector3 = move*((p.axis as Basis)*Vector3(.098*sign_x,-.026,0.))
			rise = maxf(rise,_table_rise(cup,.819))
		if _hands and p.arm!=null: rise = maxf(rise,p.arm.clear_by(p,move))
		move.origin.y += rise
	# A crouched player can reach over the right end of the desk. Raise the
	# receiver at the side of the mug instead of pushing the hand through it.
	if move.origin.x>-.31 and move.origin.y<1.21:
		var clearance := _coffee.clear_by(move*Vector3(0.,.024,0.),.137)
		clearance = maxf(clearance,_coffee.clear_by(move*p.plug,.093))
		var yaw: Basis = p.axis
		for sign_x in [-1.,1.]:
			var cup: Vector3 = move*(yaw*Vector3(.094*sign_x,-.024,0.))
			clearance = maxf(clearance,_coffee.clear_by(cup,.055))
		move.origin.y += clearance
	handset.global_transform = move
	(_mats.RedLacquer if p.side>0. else _mats.IvoryResin).set_shader_parameter("aloft",t)
	var exit: Vector3 = -(handset.global_basis*(p.axis as Basis).x)
	p.lead.stretch(to_local(handset.to_global(p.plug)),_coffee.rim,exit,-camera.global_basis.x,t)

## The receiver in the hand on that side, in the space of the lens.
static func _at_ear(side: float) -> Basis:
	var mirror := Vector3(side,1.,1.)
	var ear := -(HOLD_WAY*mirror).normalized()
	var back := -HOLD_FACE*mirror
	back = (back-ear*back.dot(ear)).normalized()
	return Basis(ear,back,ear.cross(back))

func write(tip: Vector3, down: bool, active: bool, clearance := .0) -> Vector3:
	if _writer==null:
		if not active:
			return tip
		_writer = load("res://desk/pencil/writing.gd").new()
		add_child(_writer)
	_writer.place(tip,down,active,clearance)
	if active:
		_writer.advance(.0,_hands,_sway)
		return _writer.global_position
	return tip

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
	_dub_case = _hit(Vector3(.55,.801,.044),Vector3(.124,.098,.085),"dub",.168)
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

func enter(camera: Camera3D, controller := false) -> void:
	if _telemetry != null:
		_telemetry.enter(camera,controller)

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
	# Fold the gooseneck toward the dispatcher so the channel labels clear it.
	_vhf.enter(camera,frequency,controller,_reduce_flashes or _sway<=.0)

func radio_leave() -> void:
	_vhf.leave()

func radio_handle(event: InputEvent) -> bool:
	return _vhf.handle(event)
