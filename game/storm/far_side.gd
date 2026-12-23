extends RefCounted
## The lamps of Cider Bridge on the far bank, and how they go out.
## Nothing of this exists before storm.gd far_side(true) or bridge_goes(): no
## mesh, no material, no sound. Dark again it is hidden and costs nothing.
## They hang on the feeder from the other side, so our own mains do not matter.

## Where a lamp stands as seen from the chair, in degrees to the right of north,
## how much of it the trees over there let through, and when it goes, as a share
## of the time between the first and the last.
const ROW := [
	Vector3(-4.35,.92,.0), Vector3(-2.75,.58,.10), Vector3(-.85,1.,.26),
	Vector3(3.35,.86,.40), Vector3(5.05,1.,.51),
	Vector3(8.75,.94,.77), Vector3(10.25,.72,.86), Vector3(12.65,1.,1.)]
const EYE := preload("res://duty/view.gd").EYE
const AWAY := 150.		# In front of the sheet that carries the valley.
const HEIGHT := 2.55
const REACH := 5.4		# Half a card. The halo ends inside it.
const NEAR := 16.		# The water in front of the lamps, from here
const FAR := 62.		# to the end of the channel.
const DIES := .15
## The whole of it in shares of the time it is given.
const SIREN := .16
const FIRST := .48
const LAST := .88
const CRASH := .81
const SOUNDS := "res://sound/town/yard/%s.ogg"
const EARSHOT := 15.		# A stand-in for two kilometres, like the thunder's.
const LEVEL := {"far_bell":.62,"far_siren":.66,"far_crash":.95}

var lit := PackedFloat32Array()
var age := -1.		# Seconds since the bridge began to go, or -1.
var _span := 5.
var _world: Node3D
var _row: MeshInstance3D
var _paint: ShaderMaterial
var _voices := {}
var _started := {}

func _init(world: Node3D) -> void:
	_world = world
	lit.resize(ROW.size())

## At once, for a night that is loaded or begins.
func stand(on: bool) -> void:
	age = -1.
	_hush()
	lit.fill(1. if on else 0.)
	_show()

## Whether they burn, as a whole. Halfway through its fall it still counts.
func burns() -> bool: return age>=0. or lit[0]>.5

func fall(seconds: float) -> void:
	stand(true)
	_span = clampf(seconds,3.,12.)
	age = 0.
	_started.clear()
	_sound(0.)

## When lamp i goes, in seconds from the start.
func goes_at(i: int) -> float:
	return _span*lerpf(FIRST,LAST,ROW[i].z)

func tick(delta: float) -> void:
	if age<0.: return
	age += delta
	var before := lit.duplicate()
	for i in ROW.size():
		# The arc falls away without a last flicker.
		var left := 1.-clampf((age-goes_at(i))/DIES,0.,1.)
		lit[i] = left*left
	if lit!=before: _show()
	_sound(delta)
	if age>_span and lit[-1]<=0. and _voices.values().all(func(v) -> bool: return not is_instance_valid(v) or not v.playing):
		age = -1.
		_hush()

func _show() -> void:
	var any := Array(lit).any(func(one: float) -> bool: return one>0.)
	if any and not _row: _build()
	if not _row: return
	_row.visible = any
	if any: _paint.set_shader_parameter("lit",lit)

func _build() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://storm/far_side.gdshader")
	# After the flood and the bank, before the mist and the rain in front.
	_paint.render_priority = -7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROW.size():
		var a := deg_to_rad(ROW[i].x)
		var way := Vector3(sin(a),0.,-cos(a))
		var at: Vector3 = Vector3(EYE.x,HEIGHT,EYE.z)+way*AWAY
		for streak in 2:
			for corner: Vector2 in [Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.),Vector2(-1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
				tool.set_color(Color(ROW[i].y,0.,0.))
				tool.set_uv(corner)
				tool.set_uv2(Vector2(i,streak))
				tool.add_vertex(at)
	_row = _world._add(tool.commit(),"Far bank",_paint)
	# The shader spreads the cards and lays the streaks on the water.
	_row.custom_aabb = AABB(Vector3(-60.,-3.,-160.),Vector3(120.,20.,170.))
	_paint.set_shader_parameter("reach",REACH)
	_paint.set_shader_parameter("channel",Vector2(NEAR,FAR))

func _sound(delta: float) -> void:
	for cue: Array in [["far_bell",0.,14.],["far_siren",SIREN,-9.],["far_crash",CRASH,6.]]:
		if age>=cue[1]*_span and not _started.has(cue[0]):
			_started[cue[0]] = true
			_play(cue[0],cue[2])
	# The crossing hangs on the lamps' feeder. Its bell runs down with them.
	var bell = _voices.get("far_bell")
	if age>LAST*_span and is_instance_valid(bell) and bell.playing:
		bell.volume_linear = maxf(0.,bell.volume_linear-delta*LEVEL.far_bell/1.4)
		if bell.volume_linear<=.001: bell.stop()

func _play(take: String, bearing: float) -> void:
	var path := SOUNDS % take
	if not ResourceLoader.exists(path): return
	var voice := AudioStreamPlayer3D.new()
	voice.name = take
	voice.stream = load(path)
	voice.bus = _bus()
	var a := deg_to_rad(bearing)
	voice.position = EYE+Vector3(sin(a),.06,-cos(a))*EARSHOT
	voice.unit_size = 13.
	voice.max_db = 0.
	voice.panning_strength = .77
	voice.attenuation_filter_cutoff_hz = 5400.
	voice.attenuation_filter_db = -9.
	voice.volume_linear = LEVEL[take]
	_world.add_child(voice)
	voice.play()
	_voices[take] = voice

## The weather's bus of sound.gd, so all this goes down under a voice. Without a
## station around it, as in a tool, there is none.
static func _bus() -> StringName:
	for i in range(AudioServer.bus_count-1,-1,-1):
		if AudioServer.get_bus_name(i).ends_with("_weather"): return AudioServer.get_bus_name(i)
	return &"Master"

func _hush() -> void:
	for voice in _voices.values():
		if is_instance_valid(voice):
			voice.stop()
			voice.queue_free()
	_voices.clear()
