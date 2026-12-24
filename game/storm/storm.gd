extends Node3D
## Exterior seen from Bellwether's north and west windows.
## The skyline, reflected lamp positions and parking lot share one coordinate system.

signal thunder
signal witnessed

const Room = preload("res://world/room.gd")
const Batch = preload("res://storm/batch.gd")
const Lamps = preload("res://storm/lamps.gd")
const Flood := preload("res://storm/flood.gd")
const County = preload("res://storm/county.gd")
const Patrol = preload("res://storm/patrol.gd")
const Pane = preload("res://storm/pane.gd")
const Night = preload("res://storm/night.gd")
const Dispatch = preload("res://sim/shift.gd")
const WEATHER := preload("res://storm/weather.png")
const SODIUM := Color("#ffad61")
const MERCURY := Color("#8ed8ea")
const ASPHALT := -.61
const DOOR := 7.98	# The south door. Nobody but an eye at its glass comes past it.
const LAMP := Vector3(-3.98,5.298,-38.)
const LOT_GAUGE := Vector3(.828, ASPHALT, -5.834)
# The brief sighting must clear the CRT from the chair. The held shot
# later in the shift looks through the western light, closer to the orchard.
const SIGHTING := Vector3(-1.91, ASPHALT, -9.89)
const WATCHER := Vector3(-3.46, ASPHALT, -9.89)

var _rng := RandomNumberGenerator.new()
var _weather_materials: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _bulbs: Array[MeshInstance3D] = []
var _shimmer: Array[ShaderMaterial] = []
var _twins := {}	# What the flood mirrors, and the height it stands at.
var _reserve: Array = []	# The car of the old night, with its reflection and its light in the mist.
var _empty := false
var _dawn := 0.
var _morning: OmniLight3D	# What the fog outside gives to the room.
var _coats: Array[ShaderMaterial] = []
var _patrol := Patrol.new()
var _yard := preload("res://storm/yard.gd").new()
var _atmosphere := preload("res://storm/atmosphere.gd").new()
var _scenery := Node3D.new()
var _service_truck: MeshInstance3D
var _jamb := Plane()
var _flood: MeshInstance3D
var _spill: MeshInstance3D
var _lot := preload("res://storm/lot.gd").new()
var _figure: MeshInstance3D
var _caller: RefCounted
var _fixed_witness := false
## How much of the held figure the rain lets through, and where that is going.
var _presence := 1.
var _presence_to := 1.
var _presence_over := .0
var _haze: MeshInstance3D
var _lightning: OmniLight3D
var _beacon: ShaderMaterial
var _high_bench: ShaderMaterial
var _traffic := Vector4.ZERO
var _reply := preload("res://storm/reply.gd").new()
var _glass: ShaderMaterial
var _side_glass: ShaderMaterial
var focus := preload("res://storm/focus.gd").new()
var _panes: Array[Pane] = []
var _reflections := true
var _reflection_quality := 0
var _update_glass := true
var _room_lamp := false
var _behind := .0	# Somebody at the south door, but only as the glass shows it.
var _wears := 2	# What the outline in the glass has on its head, see glass.gdshader.
var _tonight: Dictionary	# The night that belongs to. A saved one brings its own.
var _faced := false	# The window has been in view since the bus was safe.
var _next_pane := 0
var _return_view: SubViewport
var _spray: ShaderMaterial
var _water: ShaderMaterial
var _orchard: ShaderMaterial
var _static_mat: ShaderMaterial
var _electricity := -1.
var _reflected_lights := -1.
var _storm := -1.
var _water_level := -1.
var _dread := 0
var _mission_time := 0.
# How far the clock of the shift has run ahead of the weather.
var _ahead := 0.
var _hurried := false
var _age := 0.
var _next := 17.5
var _strike := -1.
var _sheet := false
var _thunder_delay := -1.
var _quiet := false
var _reduced_flash := false
var _witnessed := false
var _reveal_armed := false
var _watched := 0.
var _flash := .0
var _window := preload("res://storm/window.gd").new()
var _window_reserved := false
var _watching := true
var _background_clear := true
## What somebody who walks about out here does with it, while she is out here:
## "flood" 0..1, "ring", and "door" and "receiver" of the call box. Empty else.
var _visit := {}
var _dawn_to := 0.
var _dawn_rate := INF
var _truck: Array = []	# The county truck and what the flood shows of it.
var _taken := false
var _far: RefCounted	# The lamps beyond the river. Not there until somebody asks.

func _ready() -> void:
	add_to_group("storm")
	_scenery.name = "Bellwether exterior"
	add_child(_scenery)
	_rng.seed = 199711
	_static_mat = _weather("night_work",true)
	preload("res://storm/land.gd").new().build(self)
	var row := preload("res://storm/orchard.glb").instantiate()
	_orchard = _weather("night_orchard",true)
	_orchard.set_shader_parameter("bark",preload("res://storm/orchard_bark.png"))
	_orchard.set_shader_parameter("twigs",preload("res://storm/orchard_twigs.png"))
	_mirror(_add(row.get_node("AppleRow").mesh,"Winter apples",_orchard))
	# Wood thinner than a pixel is blended. In the flood it need not be.
	var twigs := _add(row.get_node("AppleTwigs").mesh,"Winter twigs",_weather("night_twig"))
	twigs.material_override.set_shader_parameter("twigs",preload("res://storm/orchard_twigs.png"))
	twigs.material_override.render_priority = -4
	_mirror(twigs).material_override = _orchard
	row.free()
	_parking_lot()
	var before := _scenery.get_child_count()
	_vehicle()
	_truck = _scenery.get_children().slice(before)
	var reserve := County.new()
	var others := _scenery.get_child_count()
	var lamps := reserve.build(self)
	_reserve = _scenery.get_children().slice(others)
	_yard.build(self)
	_lot.build(self)
	_spill = _lot.drift
	_watcher()
	_rain()
	_windows()
	_window.build(self,lamps,reserve.corner)
	_lightning = _light("Lightning", Vector3(-1.4,2.38,-2.13), Color("#c7eaff"), 0., 12.)
	_lightning.light_negative = false
	_lightning.omni_attenuation = .82
	sync({})

## The hands run round to ten to seven, and the panes turn from black to gray.
func _break_of_day(dawn: float) -> void:
	if dawn==_dawn: return
	_dawn = dawn
	for pane: ShaderMaterial in [_glass,_side_glass]: pane.set_shader_parameter("dawn",dawn)
	if not _morning: _morning = _light("Morning",Vector3(-.46,1.75,-1.35),Color("#b9c9d2"),0.,7.5)
	_morning.visible = dawn>0.
	_morning.light_energy = .85*dawn

## In the night that leaves the station the car of the old one is not in the lot,
## and its lamps are neither in the water nor in the rain on the glass.
func empty_lot(on: bool) -> void:
	if on==_empty: return
	_empty = on
	for node in _reserve: node.visible = not on
	_yard.booth._shell.set_shader_parameter("cleared",on)
	if not on: truck_taken(false)
	_park(on)
	far_side(on)	# From 23:47 on the lamps of the bridge burn over there.
	for s: float in [-1.,1.]:
		var lamp: Vector3 = Vector3(0.,-90.,0.) if on else County.frame()*(County.STOP*Vector3(s,1.,1.))
		var side := "stop_left" if s>0. else "stop_right"
		_glass.set_shader_parameter(side,lamp)
		_water.set_shader_parameter(side,lamp)

func _rand(low: float, high: float) -> float:
	return _rng.randf_range(low, high)

func _weather(name_: String, cloud_map := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://storm/" + name_ + ".gdshader")
	if cloud_map:
		mat.set_shader_parameter("weather", WEATHER)
	_weather_materials.append(mat)
	return mat

func _add(mesh: Mesh, label: String, material: Material=null,
		pos := Vector3.ZERO) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.material_override = material if material else _static_mat
	obj.position = pos
	obj.layers = 2
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(obj)
	return obj

## The flood shows whatever stands in it a second time, upside down. The twin
## takes the mesh and the materials, and storm/night.gdshaderinc lights it as if
## it stood upright. Call this once the original is in its place.
func _mirror(obj: MeshInstance3D) -> MeshInstance3D:
	var twin := _add(obj.mesh,"Reflection",obj.material_override)
	if not obj.material_override:
		twin.material_override = null
		for i in obj.get_surface_override_material_count():
			twin.set_surface_override_material(i,obj.get_surface_override_material(i))
	var stood := obj.transform
	var above := obj.get_parent()
	while above is Node3D and above!=_scenery:
		stood = above.transform*stood
		above = above.get_parent()
	twin.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*stood.basis,stood.origin)
	twin.extra_cull_margin = obj.extra_cull_margin
	_twins[twin] = stood.origin.y
	return twin

func _light(label: String, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.light_color = color
	light.light_energy = energy
	light.position = pos
	light.omni_range = reach
	light.shadow_enabled = false
	light.layers |= focus.YARD	# Both cameras that draw the yard need it.
	add_child(light)
	return light

func _glow(pos: Vector3, color: Color, size: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://storm/bloom.gdshader")
	mat.set_shader_parameter("tint",color)
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * size
	var halo := _add(plane, "Mist", mat, pos)
	halo.extra_cull_margin = size
	return mat

## The glass and the light. The posts and the housings are in lot.glb.
func _lamp(pos: Vector3, tint: Color, angle: float) -> void:
	var bent := pos==LAMP
	var hue := tint.srgb_to_linear()
	Lamps.glass(self,pos,Vector3(15.,6.4,1.2) if bent else Vector3(hue.r,hue.g,hue.b)*9.+Vector3.ONE*.7,angle,bent)
	var lamp := _light("Yard light",pos-Vector3.UP*.21,tint,2.77,9.7)
	lamp.light_cull_mask = 2
	lamp.omni_attenuation = .78
	_lamps.append(lamp)

func _parking_lot() -> void:
	var park := Batch.new()
	Patrol.road(park)
	_mirror(_add(park.mesh(),"Exchange road"))
	_lamp(LAMP, Color("ff7732"), 1.23)
	_lamp(Vector3(-13.,3.8,3.65), SODIUM, 2.42)
	_lamp(Vector3(15.6,4.2,-12.), MERCURY, -1.27)
	var apron := PlaneMesh.new()
	apron.size = Vector2(204.,194.)
	_water = _weather("night_water",true)
	_water.render_priority = -9
	_flood = _add(apron, "High water", _water, Vector3(.0,-.42,-14.))

func _vehicle() -> void:
	_service_truck = preload("res://storm/car_truck.gd").new().build(self)

func _watcher() -> void:
	_caller = preload("res://storm/watcher.gd").new()
	_caller.build(self,SIGHTING)
	_figure = _caller.figure
	_haze = _caller.mist
	_caller.stand(SIGHTING,.178)

## Hold the coat in the lot without consuming an incidental lightning sighting.
## The caller controls duration. No sound, flash, or state-change signal is sent.
## With a time in seconds the rain thins in front of it instead of a cut.
func set_witness(on: bool, place := WATCHER, over := .0) -> void:
	if on:
		_presence_to = 1.
		_presence_over = over
	if _fixed_witness == on:
		return
	_fixed_witness = on
	var near := not on or place == SIGHTING
	_caller.stand(place if on else SIGHTING,.178 if near else .29)
	_figure.material_override.set_shader_parameter("held",on)
	_presence = .0 if on and over > .0 else 1.
	_show_witness(on)

## Let the rain close over the held figure again.
func release_witness(over: float) -> void:
	_presence_to = .0
	_presence_over = over

func _show_witness(on: bool) -> void:
	_haze.visible = on
	_figure.visible = on
	var held := smoothstep(.0,1.,_presence)
	_haze.material_override.set_shader_parameter("strength",held if _fixed_witness else .117)
	_figure.material_override.set_shader_parameter("presence",held if _fixed_witness else .0)
	var standing := on and (not _fixed_witness or held > .5)
	_water.set_shader_parameter("caller",_caller.contact() if standing else Vector4.ZERO)
	_caller.follow()

func _ease_witness(delta: float) -> void:
	if not _fixed_witness or _presence == _presence_to:
		return
	_presence = move_toward(_presence,_presence_to,delta/maxf(_presence_over,.001))
	if _presence <= .0 and _presence_to <= .0:
		set_witness(false)
	else:
		_show_witness(true)

func _rain() -> void:
	_spray = preload("res://storm/rainfall.gd").new().build(self)
	_caller.wet(self,_spray,[[SIGHTING,.178],[WATCHER,.29]])
	Flood.fill(self)

func _windows() -> void:
	_glass = _weather("glass")
	_glass.set_shader_parameter("water",preload("res://storm/pane_water.png"))
	_glass.set_shader_parameter("runs",preload("res://storm/pane_runs.png"))
	_glass.set_shader_parameter("grime",preload("res://storm/pane_grime.png"))
	for s: float in [-1.,1.]:
		_glass.set_shader_parameter("stop_left" if s>0. else "stop_right",County.frame()*(County.STOP*Vector3(s,1.,1.)))
	_glass.render_priority = 1
	var north := QuadMesh.new()
	north.size = Vector2(3.31,1.358)
	var pane := _add(north,"North glass",_glass,Vector3(-.46,1.501,-1.7))
	_panes.append(Pane.new(self,pane,north.size.x))
	# Join the eastern jamb to the far, left corner of the truck's
	# axis-aligned bounds. From beyond this plane, even that corner
	# projects onto solid wall. Give the frame five centimetres of slack.
	var edge := pane.global_position + Vector3.RIGHT*(.5*north.size.x+.05)
	var bounds := _service_truck.global_transform*_service_truck.get_aabb()
	var span := bounds.position-edge
	if span.x>.0 and span.z<.0:
		_jamb = Plane(Vector3(-span.z,.0,span.x).normalized(),edge)
	_side_glass = _glass.duplicate()
	_weather_materials.append(_side_glass)
	var west := QuadMesh.new()
	west.size = Vector2(3.02,1.52)
	var obj := _add(west, "West glass", _side_glass, Vector3(-3.7,1.69,.24))
	obj.rotation.y = PI*.5
	_panes.append(Pane.new(self,obj,west.size.x))
	focus.bind([pane,obj],func() -> bool: return _scenery.visible and _panes.any(func(p) -> bool: return p.in_frame))
	add_child(focus)

func _lot_height(state: Dictionary, now: float) -> float:
	if _visit.has("flood"): return lerpf(-.45,-.02,clampf(_visit.flood,0.,1.))
	var context: Dictionary = state.get("context",{})
	if not context.has("water"):
		# The short shift has no modeled river beyond its first evacuation.
		return lerpf(-.446,-.071,clampf(now/2900.,.0,1.))
	# The foundation is on higher ground. River stage drives the shallow
	# backing-up of the road ditch, not a metre-for-metre rise indoors.
	var stage := float(context.water)
	var lot := lerpf(-.446,-.019,clampf(inverse_lerp(2.10,7.86,stage),.0,1.))
	# On the falling limb the ditch drains. Expose the third yellow nosing
	# by June's last report. Derive it from the gauge on every seek/reload.
	if now >= 12315.:
		lot = lerpf(lot,-.432,smoothstep(.0,.80,7.86-stage))
	return lot

## New shifts and explicit restores need this even at the same clock stamp.
## Clear pending transients before the authoritative state is synchronized.
func reset_timeline() -> void:
	if not _figure:
		return
	set_witness(false)
	_show_witness(false)
	_witnessed = false
	_reveal_armed = false
	_watched = .0
	_dread = 0
	_strike = -1.
	_sheet = false
	_thunder_delay = -1.
	_next = 17.5
	_mission_time = .0
	_hurried = false
	_ahead = .0
	_window_reserved = false
	_background_clear = true
	_window.sync({},false)
	_patrol.sync(self,{},.0,false)
	_move_traffic(Vector4.ZERO)
	_yard.payphone(false,false)
	_reply.sync({})
	_atmosphere.reset()
	_set_flash(.0)
	_next_pane = 0
	for pane in _panes:
		pane.invalidate()

# The cut comes into view between two stands of fir. Passenger lamps and
# rescue lights reach the glass even on battery. No local timeline to save:
# seek to the positions on the present road, never to the forecast.
static func ridge_traffic(state: Dictionary, now: float, reduced: bool) -> Vector4:
	const ENTER := Dispatch.BUS+Dispatch.LEAD
	const EXIT := Dispatch.MEDIC+Dispatch.LEAD
	if now<ENTER or now>=EXIT or state.get("chapter",1)!=1 or state.get("title",false):
		return Vector4.ZERO
	var units: Dictionary = state.get("vehicles",{})
	var bus := .0
	var medic := .0
	var age := now-ENTER
	var gain := smoothstep(0.,8.,age)*(1.-smoothstep(EXIT-18.,EXIT,now))
	if units.get("Bus 7","")=="Ridge Cut":
		bus = 10.8+2.56*smoothstep(.0,82.,age)+1.86*smoothstep(137.,344.,age)
		if units.get("Medic 3","")=="blocked":
			# Reach his bumper and keep the same gap for the rest of the climb.
			medic = lerpf(1.4,bus-3.87,smoothstep(.0,54.,age))
	elif units.get("Medic 3","")=="Ridge Cut":
		var remaining := float(state.get("context",{}).get("medic_eta",-1.))-now
		if remaining>40. and remaining<123.:
			medic = lerpf(18.,1.4,(remaining-40.)/83.)
			gain *= smoothstep(40.,49.,remaining)*(1.-smoothstep(114.,123.,remaining))
	if bus==.0 and medic==.0:
		return Vector4.ZERO
	var rotor := .67 if reduced or medic==.0 else .67+.26*cos(age*TAU*.813)
	return Vector4(bus,medic,gain,rotor)

func _move_traffic(lights: Vector4) -> void:
	if _traffic!=lights:
		_traffic = lights
		_high_bench.set_shader_parameter("traffic",lights)

## The ripples below the windows show how much light there is behind them.
func _light_flood() -> void:
	_water.set_shader_parameter("room",.65*maxf(0.,_reflected_lights)+(.35 if _room_lamp else 0.))

## Whose outline the window shows. In the old nights she has her headset on. The new
## night begins with somebody else in the glass, with a rain hat. Once the bus is safe
## and she has had that window in view and then out of it, it is she for good. A night
## that was saved after the bus begins with her.
func _dress(night: Dictionary, town: bool) -> void:
	var now := 2
	if town:
		now = 0
		if not night.get("flags",{}).has("bus_saved"):
			now = 1
			_faced = false
		elif _wears==1 and is_same(_tonight,night):
			var eyes := get_viewport().get_camera_3d()
			var seen: bool = eyes!=null and _panes[0]._seen(eyes)
			_faced = _faced or seen
			if seen or not _faced: now = 1
	_tonight = night
	if now!=_wears:
		_wears = now
		_glass.set_shader_parameter("wears",now)

## Update from gameplay. "time" is dispatch time in seconds since 23:47.
func sync(state: Dictionary) -> void:
	var now := float(state.get("time",.0))
	var rewound := now < _mission_time - 1.
	if rewound:
		reset_timeline()
	_hurried = state.get("hurried",false)
	if _hurried and not rewound:
		_ahead += now-_mission_time
	_mission_time = now
	var tension := int(state.get("horror",0))
	if tension < 2:
		_witnessed = false
		_reveal_armed = false
	elif state.get("witnessed",false):
		_witnessed = true
		_reveal_armed = false
	elif (_dread < 2 or rewound) and not _witnessed:
		_reveal_armed = true
		_watched = 0.
	_dread = tension
	_watching = state.get("watching",true) and not state.get("enlarged",false)
	_background_clear = state.get("background_clear",true)
	_reflections = state.get("reflections",true)
	focus.allowed = state.get("focus",true)
	_reflection_quality = clampi(int(state.get("reflection_quality",0)),0,1)
	_update_glass = _watching or state.get("title",false)
	var behind := float(state.get("behind",0.))
	if behind!=_behind:
		_behind = behind
		_glass.set_shader_parameter("visitor",behind)
	_dress(state.get("context",{}),state.has("place"))
	var lamp: bool = state.get("lamp",false) and (state.get("power",true) or state.get("lamp_held",false))
	if lamp!=_room_lamp:
		_room_lamp = lamp
		_glass.set_shader_parameter("task_light",lamp)
		_light_flood()
	_quiet = bool(state.get("silence",false))
	_reduced_flash = bool(state.get("reduced_flashes",false)) or not state.get("flicker",true)
	# On a hurried clock a turning lamp would flicker. Hold those steady too.
	var steady := _reduced_flash or _hurried
	_patrol.sync(self,state,now,steady)
	_move_traffic(ridge_traffic(state,now,steady))
	_yard.payphone(bool(_visit.get("ring",state.get("payphone",false))),_reduced_flash)
	var context: Dictionary = state.get("context",{})
	_reply.sync(context.get("flags",{}))
	if _visit.is_empty(): _yard.booth.sync(context,now,now-_ahead)

	# Inputs arrive every game frame. Only mutate render objects when a perceptible
	# change occurs. The small quantization also avoids noise near exact save times.
	_break_of_day(snappedf(float(state.get("dawn",0.)),.004))
	var intensity := snappedf(clampf(float(state.get("rain",.63)),.0,1.),.001)
	if _storm != intensity:
		_storm = intensity
		for mat: ShaderMaterial in [_glass,_side_glass]:
			mat.set_shader_parameter("rain",_storm)
	var power := 1. if state.get("power",true) else .0
	_atmosphere.weather(_storm)
	if _electricity != power:
		_electricity = power
		_glass.set_shader_parameter("street_power",power)
		_side_glass.set_shader_parameter("street_power",power)
		for paint in _coats:
			paint.set_shader_parameter("electricity",power)
		for light in _lamps:
			light.visible = power > .5
		for obj in _bulbs:
			obj.visible = power > .5
		for mat in _shimmer:
			mat.set_shader_parameter("strength",power)
	# No independent incident timer. A director seek supplies the same cue
	# on either side of a save and can withdraw it on any frame.
	var cue: Dictionary = state.get("window_cue",{})
	var allowed := not cue.is_empty() and _window.valid(cue) and approach_clear(state)
	_window_reserved = bool(state.get("reserve_window",false)) or allowed
	if _window_reserved or not _background_clear:
		_watched = .0
	if allowed or _window.gain>.0 or _window.spill.visible:
		_window.sync(cue if allowed else {},_reduced_flash)
	var reflected := power if state.get("lights",true) else .0
	if reflected != _reflected_lights:
		_reflected_lights = reflected
		_glass.set_shader_parameter("electricity",reflected)
		_side_glass.set_shader_parameter("electricity",reflected)
		_light_flood()
	_raise(snappedf(_lot_height(state,now),.0005))
	_night()

func _raise(waterline: float) -> void:
	if waterline == _water_level: return
	_water_level = waterline
	_flood.position.y = waterline
	_lot.rise(waterline)
	_figure.material_override.set_shader_parameter("waterline",waterline)
	for twin: MeshInstance3D in _twins:
		twin.position.y = 2.*waterline-_twins[twin]

## The yard is walked in (town/yard). Called again whenever something changes,
## and with nothing in it when she has gone. sync() keeps to it in between.
func visit(with: Dictionary) -> void:
	var over := with.is_empty() and not _visit.is_empty()
	_visit = with
	_water.set_shader_parameter("abroad",0. if with.is_empty() else 1.)
	if over:
		_yard.booth.pose(0.)
		tread(Vector4.ZERO,[])
		rain_round(Vector4.ZERO)
		return
	_yard.payphone(bool(with.get("ring",false)),_reduced_flash)
	_yard.booth.pose(float(with.get("door",0.)),with.get("receiver"),float(with.get("steam",0.)))
	_raise(_lot_height({},_mission_time))
	_night()

func flood_level() -> float: return _water_level

## First gray light, 0 to 1, over so many seconds. Holds until it is called again.
func dawn(level: float, over := 0.) -> void:
	_dawn_to = clampf(level,0.,1.)
	_dawn_rate = 1./over if over>0. else INF
	if over<=0.: Night.dawn(_dawn_to)

## Somebody wades. Feet is where she stands and how much she stirs it, 0 to 1.
## Each step sends off a ring: where, how old in seconds, how strong. At most six.
func tread(feet: Vector4, steps: Array[Vector4]) -> void:
	_water.set_shader_parameter("walker",feet)
	if feet.w>0. or not steps.is_empty():
		var rings := steps.duplicate()
		rings.resize(6)
		_water.set_shader_parameter("steps",PackedVector4Array(rings))

## Rain falls round whoever is out in it, not only where the windows show it.
func rain_round(at: Vector4) -> void: _spray.set_shader_parameter("round_her",at)

## Cider Bridge goes, and the far bank with it. Bell, siren, the lamps from left
## to right and a crash that comes late, all within so many seconds (3 to 12).
func bridge_goes(seconds: float) -> void:
	far_side(true)
	_far.fall(seconds)

## The night that leaves the station: what its flags say about the yard and the far
## bank is so at once, whether she has just done it or loads it. Costs nothing when
## it is asked every frame. empty_lot() begins and ends such a night.
func tonight(flags: Dictionary) -> void:
	truck_taken(flags.has("exchange_called"))
	var lit: bool = not flags.has("bus_saved")
	# While the bridge goes nobody touches its lamps.
	if _far and _far.age>=0.: return
	if lit!=(_far!=null and _far.burns()): far_side(lit)

## Moves the county truck and what the flood shows of it.
func _park(lot: bool) -> void:
	const Truck := preload("res://storm/car_truck.gd")
	var was := Transform3D(Basis(Vector3.UP,Truck.YAW),Truck.PARK)
	var new := Transform3D(Basis(Vector3.UP,Truck.LOT_YAW),Truck.LOT)
	var by := new*was.affine_inverse() if lot else was*new.affine_inverse()
	for node: Node3D in _truck:
		if node in _twins:
			var upright := Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*node.basis,Vector3(node.position.x,_twins[node],node.position.z))
			upright = by*upright
			_twins[node] = upright.origin.y
			node.transform = Transform3D(Basis.from_scale(Vector3(1.,-1.,1.))*upright.basis,Vector3(upright.origin.x,node.position.y,upright.origin.z))
		else: node.transform = by*node.transform
	for i in _service_truck.get_surface_override_material_count():
		for body: MeshInstance3D in [_service_truck]+_truck.filter(func(node: Node) -> bool: return node is MeshInstance3D):
			var coat: ShaderMaterial = body.get_surface_override_material(i)
			coat.set_shader_parameter("car_lot",3 if lot else 0)
			coat.set_shader_parameter("parked",1. if lot else 0.)
	Flood.fill(self)

## The water has taken the truck on her way to the exchange.
func truck_taken(on: bool) -> void:
	if on==_taken: return
	_taken = on
	for node in _truck: node.visible = not on
	Flood.shade_truck(_water,not on)

## The far bank as a loaded night finds it: its lamps lit, or dark for good.
func far_side(on: bool) -> void:
	if not _far:
		if not on: return
		_far = preload("res://storm/far_side.gd").new(self)
	_far.stand(on)

## Actual visibility of the parked car from the desk or an inspection
## position. Each sample must clear the sash, sill and overhanging shade.
## This only observes the camera. The director owns player intent and timing.
func valley_view(cam: Camera3D) -> bool:
	if not is_instance_valid(cam) or not cam.is_inside_tree():
		return false
	var eye := cam.global_position
	if eye.z<=-1.7 or eye.z>4. or eye.y<.82 or absf(eye.x)>3.64:
		return false
	var aperture := cam.get_viewport().get_visible_rect()
	var inner := aperture.grow_individual(-aperture.size.x*.071,-aperture.size.y*.163,
			-aperture.size.x*.071,-aperture.size.y*.124)
	var body := County.frame()
	var count := 0
	for point: Vector3 in [Vector3(.34,1.46,-.26),Vector3(.97,.981,.29),
			Vector3(.89,.83,1.943),County.STOP]:
		var p := body*point
		if not cam.is_position_in_frustum(p) or not inner.has_point(cam.unproject_position(p)):
			continue
		var glass := eye.lerp(p,(-1.70-eye.z)/(p.z-eye.z))
		if glass.x< -2.058 or glass.x>1.14 or glass.y<.88 or glass.y>2.12:
			continue
		if absf(glass.x+1.025)<.058 or absf(glass.x-.05)<.058:
			continue
		if glass.x< -1.025 and glass.y>1.89:
			continue
		count += 1
	return count>=2

## The shift owns routes and unit availability. Protect active visual clues
## and the natural lightning delay without starting a second event clock.
func approach_clear(state: Dictionary = {}) -> bool:
	if not is_node_ready() or _strike>=.0 or _thunder_delay>.0 or _fixed_witness or _figure.visible:
		return false
	if not state.get("power",_electricity>.5) or state.get("payphone",false):
		return false
	if _reply.ridge.visible or _reply.lot.visible or _yard._alarm.light_energy>.0:
		return false
	var context: Dictionary = state.get("context",state)
	var flags: Dictionary = context.get("flags",{})
	if flags.get("ridge_reply",false) or flags.get("lot_reply",false):
		return false
	if _patrol.body and _patrol.body.visible:
		return false
	return Patrol.patrol_elapsed(context,float(state.get("time",_mission_time)))<.0

func flash_strength() -> float:
	return _flash

## For half a second after a stroke the eye finds everything indoors darker.
func dazzled() -> float:
	if _strike<0. or _reduced_flash: return 0.
	return smoothstep(.20,.62,_strike)*(1.-smoothstep(.66,1.07,_strike))

func thunder_origin() -> Vector3:
	# The thunder mix is normalized for a 12–16 m spatial proxy. Retain
	# the actual strike's bearing when the player turns during the delay.
	return to_global(_atmosphere.bearing*13.2+Vector3.UP*5.41)

func _in_sight() -> bool:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return false
	var eyes := cam.global_position
	if _patrol.body and _patrol.body.visible:
		return false
	var head := SIGHTING + Vector3.UP * 1.7
	if eyes.z <= -1.7 or not cam.is_position_in_frustum(head):
		return false
	var frame := get_viewport().get_visible_rect()
	var on_screen := cam.unproject_position(head)
	if not frame.grow_individual(-frame.size.x*.077,-frame.size.y*.094,
			-frame.size.x*.077,-frame.size.y*.193).has_point(on_screen):
		return false
	var p := eyes.lerp(head, (-1.7 - eyes.z)/(head.z - eyes.z))
	if p.x < -2.058 or p.x > 1.14 or p.y < .88 or p.y > 2.12:
		return false
	return absf(p.x+1.025)>.054 and absf(p.x-.05)>.054

func _set_flash(intensity: float) -> void:
	var strength := intensity * (.21 if _reduced_flash else 1.)
	_flash = clampf(strength,.0,1.)
	_atmosphere.flash(strength)
	if _haze.visible and not _fixed_witness:
		# A fold in the rain. Ease the outline through the cloud pulse and
		# let the flood reclaim it before the incidental mesh is hidden.
		var presence := smoothstep(.0,.24,_strike)*(1.-smoothstep(.486,1.052,_strike))
		_figure.material_override.set_shader_parameter("presence",presence*.91)
		_caller.follow()
		_haze.material_override.set_shader_parameter("strength",presence*(.117+strength*.163))
	# The silent one stands over the south steps. Little of it reaches the
	# windows, so the hall is lit from the door and not from the desk.
	var windows := strength * (.125 if _sheet else 1.)
	_lightning.light_energy = windows * 2.89
	Room.lightning(windows)
	for mat in _weather_materials:
		mat.set_shader_parameter("flash",strength)
	_night()

## Everything outside that is lit by storm/night.gdshaderinc reads this.
func _night() -> void:
	# "hush" takes the lamps of the yard back, and the windows of the station stay.
	Night.feed(_flash,maxf(_electricity,0.)*float(_visit.get("hush",1.)),maxf(_storm,0.),_water_level)

## Start a lightning event. Optional sighting is one-shot per visit.
func strike(reveal := false) -> void:
	# Decide once, before the cloud brightens. Incoming speech clears the
	# dwell clock without cancelling the weather or consuming the visit.
	# A change during the pulse cannot add or abruptly remove a silhouette.
	var show := reveal and _background_clear and _strike<.0 and not _witnessed and not _fixed_witness
	_watched = .0
	_strike = .0
	# Whoever looks out over the steps has the south in front of her.
	var eye := get_viewport().get_camera_3d()
	var south := eye!=null and eye.global_position.z>DOOR
	_lightning.position = _atmosphere.begin(show or _fixed_witness,_reduced_flash or south)
	if south: _atmosphere.bearing = Vector3(-.19,0.,.982)
	Night.strike(_atmosphere.bearing,1. if _atmosphere._live>=0 else 0.)
	_next = _rand(32.,69.) / (.57 + _storm*.74)
	_thunder_delay = _rand(1.8, 4.7)
	if show:
		_show_witness(true)
		_witnessed = true
		_reveal_armed = false
		witnessed.emit()

## A single flash behind the south door, with no thunder to follow. It is
## the only light that can come while the storm itself holds still.
func sheet() -> void:
	if _strike >= .0:
		return
	_strike = .0
	_sheet = true
	_lightning.position = _atmosphere.begin(false,true)
	Night.strike(_atmosphere.bearing,0.)

func flashing() -> bool:
	return _strike >= .0

func patrol_passing() -> bool:
	return _patrol.body != null and _patrol.body.visible

## Puts the patrol car on its road, out of sight, before anybody waits for it.
func set_out() -> void:
	_patrol.stand_by(self)

## The physical surveillance monitor may see the flooded apron while
## the main eye looks away. Retain the shared meshes on capture frames
## only. This secondary view never drives mirrors, weather or sightings.
func bind_return(view: SubViewport) -> void:
	_return_view = view

func _return_due() -> bool:
	if not is_instance_valid(_return_view) or not _return_view.is_inside_tree():
		return false
	var mode := _return_view.render_target_update_mode
	if mode==SubViewport.UPDATE_ONCE and not RenderingServer.frame_post_draw.is_connected(_finish_return):
		RenderingServer.frame_post_draw.connect(_finish_return,CONNECT_ONE_SHOT)
	return mode in [SubViewport.UPDATE_ONCE,SubViewport.UPDATE_ALWAYS]

func _finish_return() -> void:
	# The Compatibility renderer can leave UPDATE_ONCE cached on the
	# scene node after consuming it. A new monitor capture rearms it.
	if is_instance_valid(_return_view) and _return_view.render_target_update_mode==SubViewport.UPDATE_ONCE:
		_return_view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _hall_blocks_view(cam: Camera3D, p: Vector3) -> bool:
	if p.z<=4. or p.z>=7.60 or absf(p.x)>=.80 or p.y<=.80 or p.y>=2.31:
		return false
	# The rear wire glass is opaque. Both real window banks are through
	# the 1.78 × 2.31 m doorway at z=4. Keep a 15 cm border on every
	# side. A single plane must exclude the entire opening.
	for plane in cam.get_frustum():
		if plane.distance_to(Vector3(.0,1.155,4.))>plane.normal.abs().dot(Vector3(1.04,1.31,.15)):
			return true
	return false

func _frame(cam: Camera3D) -> void:
	# Exterior and peephole cameras must see past the station.
	# Lights stay on the parent so a flash still reaches the wall behind you.
	if not cam:
		_service_truck.visible = true
		_scenery.visible = true
		return
	var p := cam.global_position
	var inside := p.x > -3.61 and p.x < 3.66 and p.z > -1.61 and p.z < 4. and p.y > .0 and p.y < 2.85
	var blocked := not inside and is_instance_valid(_return_view) and _hall_blocks_view(cam,p)
	var show := _return_due() or not (inside or blocked)
	# Standalone exterior tools have no interior walls. When the
	# in-room monitor captures, its lens may see around the jamb.
	var service := show or _empty or not is_instance_valid(_return_view) or not _jamb.is_point_over(p)
	if _service_truck.visible!=service:
		_service_truck.visible = service
	# In the lens of the south door the eye rests on the desk as well, and
	# the panes behind it are as wet and as soft as from the chair.
	var lens := p.z>7.6 and p.z<7.9 and absf(p.x)<.3
	for pane in _panes:
		pane.in_frame = not blocked and (inside or lens or (_update_glass and _reflections)) and pane._seen(cam)
		show = show or pane.in_frame
	if _scenery.visible != show:
		_scenery.visible = show

func _refresh_windows(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	_frame(camera)
	if _update_glass or not _reflections:
		var lighting := _reflected_lights+2.*_electricity+(4. if _room_lamp else .0)
		# At most one mirror update per frame, even when facing the corner.
		var first := _next_pane
		var changed := _panes[first].tick(camera,delta,_reflections,lighting,false,_reflection_quality)
		if changed:
			_next_pane = 1-first
		_panes[1-first].tick(camera,delta,_reflections,lighting,changed,_reflection_quality)

func _process(delta: float) -> void:
	_age += delta
	if _far: _far.tick(delta)
	if Night.gray!=_dawn_to: Night.dawn(move_toward(Night.gray,_dawn_to,delta*_dawn_rate))
	if _hurried:
		_ahead -= delta
	if _panes[0].view:
		_refresh_windows(delta)
	_yard.tick(delta)
	# During a manual carrier test the visible reference is the red marker.
	# Keep it lit above the paired white lamps for the whole observation.
	var fixed := _reduced_flash or _reply.ridge.visible or _reply.lot.visible
	var red := 1.37 if fixed else .61+smoothstep(.55,.97,cos(_age*2.3)) * 1.16
	_beacon.set_shader_parameter("strength",red)
	_high_bench.set_shader_parameter("beacon",red)
	_ease_witness(delta)
	if _quiet:
		if _sheet:
			_brighten(delta)
		elif _strike >= .0:
			_set_flash(0.)
			_strike = -1.
			_show_witness(_fixed_witness)
		_thunder_delay = -1.
		return
	if _thunder_delay > .0:
		_thunder_delay -= delta
		if _thunder_delay <= .0:
			thunder.emit()
	if _window_reserved and _strike<.0:
		return
	_next -= delta
	if _reveal_armed and _strike < .0 and not _fixed_witness:
		if _background_clear and _watching and _in_sight():
			_watched += delta
			if _watched > 1.15:
				strike(true)
		else:
			_watched = .0
	if _next <= .0 and _storm > .18:
		strike()
	if _strike >= .0:
		_brighten(delta)

func _brighten(delta: float) -> void:
	_strike += delta
	# Single broad cloud pulse with one muted secondary return.
	var flash := smoothstep(.0,.099,_strike) * (1. - smoothstep(.11,.82,_strike))
	if not _reduced_flash:
		flash += .31 * maxf(.0, 1.-absf(_strike-.32)*10.)
	_set_flash(flash)
	if _strike > 1.07:
		_show_witness(_fixed_witness)
		_strike = -1.
		_sheet = false
