extends Node3D
## Practical props at Bellwether. The simulation owns power, phone and document state.

const CONSOLE := preload("res://desk/console.glb")
const PRINTS := preload("res://desk/printshop.png")
const PHOTO := preload("res://art/photo.png")
const LATE_PHOTO := preload("res://art/photo_late.png")
const WALNUT := preload("res://desk/walnut.jpg")
const WEAR := preload("res://desk/bakelite.png")
const Display := preload("res://desk/terminal.gd")

const LEDs := {
	"RedRing": Color("ff7424"), "BeigeRing": Color("ffc140"),
	"TapeLed": Color("ff4432"), "SystemLed": Color("61ff83"), "DiskLed": Color("f74b17"),
	"RadioLed": Color("ffbd43"), "Bulb": Color("ffd183"),
	"Reflector": Color("ffc871"), "Meter": Color("ffc772")
}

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
const FACE_NORMAL := Vector3(-.186895,0.,.98238)
var _seek := 0.
var _chatter := .0
var _fan: MeshInstance3D
var _blades: MeshInstance3D
var _phones := {}
var _power := true
var _spinning := true
var _running := 1.0
var _open := false
var _hand := ""
var _ring := ""
var _initialized := false
var _elapsed := 0.0
var _swing := 0.0

func _ready() -> void:
	_model = CONSOLE.instantiate()
	add_child(_model)
	# Keep material state independent between saves and in-editor previews.
	for mesh in _model.find_children("*","MeshInstance3D",true,false):
		_apply_materials(mesh)
	_vu = _model.get_node("VuNeedle")
	_dial = _model.get_node("TuningMark")
	_reels.assign([_model.get_node("Supply"),_model.get_node("Takeup")])
	_fan = _model.get_node("FanHead")
	_blades = _fan.get_node("Blades")
	_drawer = _model.get_node("RightDrawer0")
	_lights()
	_collision()
	_phone("Red",1.0)
	_phone("Beige",-1.0)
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
	var lead := MeshInstance3D.new()
	lead.mesh = ImmediateMesh.new()
	lead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lead.visible = false
	lead.material_override = StandardMaterial3D.new()
	lead.material_override.albedo_color = Color("761810" if side > 0 else "a58e73")
	add_child(lead)
	var cable_yaw := Basis(Vector3.UP,-side*.244)
	_phones[kind.to_lower()] = {
		"body":body, "handset":handset, "side":side, "cord":fixed_cord,
		"lead":lead, "rest":handset.transform, "home":body.position,
		"jack":body.position + cable_yaw * Vector3(side*.106,.031,.049),
		"plug":cable_yaw * Vector3(side*.135,-.027,0),
		"lift":0.0, "led":_mats[kind+"Ring"]
	}

func sync(state: Dictionary) -> void:
	_mats.Photo.albedo_texture = LATE_PHOTO if int(state.get("horror",0)) >= 2 else PHOTO
	_power = state.get("power",true)
	_spinning = _power and state.get("fan",true)
	_open = state.get("drawer",false)
	_hand = state.get("receiver","")
	_reduce_flashes = state.get("reduced_flashes",false)
	var ring := str(state.get("ringing",""))
	if _ring != ring:
		_ring = ring
		_bell_time = 0.
	var light_on: bool = _power and state.get("lamp",true)
	_task.light_energy = .41 if light_on else 0.
	_spill.light_energy = .045 if _power else .022
	_mats.Bulb.emission_energy_multiplier = 1.9 if light_on else 0.
	_mats.Reflector.emission_energy_multiplier = .46 if light_on else 0.
	_mats.RadioLed.emission_energy_multiplier = .54 if _power else .28
	_mats.SystemLed.emission_energy_multiplier = .61 if _power else .3
	_mats.Meter.emission_energy_multiplier = .46 if _power else .26
	_display.set_shader_parameter("brightness",1.0 if _power else .62)
	_tuner.set_shader_parameter("brightness",1.0 if _power else .5)
	_display.write(str(state.get("screen","BELLWETHER     23:47:00\nNIGHT DISPATCH\n--------------------------\nTOWER ON  /  RIVER 2.1 m\n\nQUARRY CLOSED / BANK LOST\n\nFIRE TWO 154.3    SO 155.7\nMEDIC 3            EXT3103")))
	_tape_playing = state.get("tape_playing",false)
	_radio_playing = state.get("radio_playing",false)
	_mats.TapeLed.emission_energy_multiplier = .79 if _tape_playing else .0
	var freq := str(state.get("frequency","155.7"))
	if freq != _frequency:
		_frequency = freq
		_tuner.write(freq)
		_next_angle = remap(clampf(freq.to_float(),150.,163.),150.,163.,2.3,-2.3)
		_seek = .4 if _initialized else 0.
		if not _initialized:
			_dial_angle = _next_angle
			_dial.basis = Basis(FACE_NORMAL,_dial_angle)
	if not _initialized:
		_running = 1. if _spinning else 0.
		_drawer.position.z = .273 if _open else -.01
		_initialized = true

func _process(delta: float) -> void:
	_elapsed += delta
	_running = move_toward(_running,1. if _spinning else 0.,delta*.83)
	_swing += _running*delta*.604
	_fan.rotation.y = -.31 + .585*sin(_swing)
	_blades.rotation.z -= _running*delta*12.47
	_drawer.position.z = move_toward(_drawer.position.z,.273 if _open else -.01,delta*.81)
	_drawer_handle.position.z = .5 + _drawer.position.z
	_mats.DiskLed.emission_energy_multiplier = .69 if _power and fmod(_elapsed,2.79) < .173 else 0.
	_update_instruments(delta)
	for key in _phones:
		_animate_phone(_phones[key], key == _hand, key == _ring, delta)

func _update_instruments(delta: float) -> void:
	_seek = maxf(0., _seek-delta)
	var signal_level := .25 + .019*sin(_elapsed*3.)
	if _radio_playing or _seek > 0.:
		signal_level = 1.03 + .39*sin(_elapsed*11.4) + .127*sin(_elapsed*43.)
	_chatter = lerpf(_chatter,signal_level,1.-exp(-15.*delta))
	_vu.basis = Basis(FACE_NORMAL,.92-_chatter)
	_dial_angle = move_toward(_dial_angle,_next_angle,delta*6.7)
	_dial.basis = Basis(FACE_NORMAL,_dial_angle)
	if _tape_playing:
		for spindle in _reels:
			spindle.basis = Basis(Vector3.UP.rotated(Vector3.RIGHT,.278).rotated(Vector3.UP,.128),_elapsed*3.1)

func _animate_phone(p: Dictionary, picked: bool, ringing: bool, delta: float) -> void:
	var buzz := false
	if ringing:
		var red := _ring == "red"
		if _bell_time >= (5.65 if red else 6.):
			_bell_time = 0.
		buzz = _bell_time < (1.25 if red else 1.32)
		_bell_time += delta
	p.led.emission_energy_multiplier = .63 if _reduce_flashes and ringing else (1.5 if buzz else 0.)
	p.body.position = p.home + Vector3(.00125*sin(_elapsed*95.),0,0) if buzz else p.home
	if not picked and p.lift <= 0.:
		return
	p.lift = move_toward(p.lift, 1. if picked else 0., delta*2.47)
	var camera := get_viewport().get_camera_3d()
	var handset: MeshInstance3D = p.handset
	var up: bool = p.lift > 0. and camera != null
	p.cord.visible = not up
	p.lead.visible = up
	if not up:
		handset.transform = p.rest
		return
	var near_right := camera.project_position(get_viewport().get_visible_rect().size*Vector2(.90,.745),.362)
	var basis := camera.global_basis * Basis(Vector3.BACK,-1.14) * Basis(Vector3.RIGHT,.4)
	if p.side < 0.:
		basis *= Basis(Vector3.UP,PI)
	var t := smoothstep(0.,1.,p.lift)
	var move: Transform3D = p.body.global_transform * p.rest
	move = move.interpolate_with(Transform3D(basis,near_right),t)
	move.origin.y += .224*sin(PI*t)
	handset.global_transform = move
	_stretched_cord(p.lead.mesh,p.jack,to_local(handset.to_global(p.plug)))

func _stretched_cord(mesh: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	# A sagging return lead remains physically attached to both plugs during calls.
	mesh.clear_surfaces()
	var mid := a.lerp(b,.5)
	mid.y -= minf(.47,a.distance_to(b)*.27)
	var previous := a
	var last_axis := Vector3.RIGHT
	var previous_ring := PackedVector3Array()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		var t := float(j)/12.
		var point := a.lerp(mid,t).lerp(mid.lerp(b,t),t)
		var tangent := (mid-a).lerp(b-mid,t).normalized()
		var axis := last_axis.slide(tangent).normalized()
		var ring := PackedVector3Array()
		for i in 6:
			ring.append(axis.rotated(tangent,TAU*i/6.)*.0033)
		if not previous_ring.is_empty():
			for i in 6:
				var k := (i+1)%6
				for v in [i,k,i+6,k,k+6,i+6]:
					var normal: Vector3 = (ring[v%6] if v>=6 else previous_ring[v]).normalized()
					mesh.surface_set_normal(normal)
					mesh.surface_add_vertex((point if v>=6 else previous)+normal*.0033)
		last_axis = axis
		previous_ring = ring
		previous = point
	mesh.surface_end()
