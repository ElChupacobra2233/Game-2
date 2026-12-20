extends Node
## The speaker is a close, centered feed. The bells, weather and hallway use world
## coordinates so turning away changes their direction, never the call's clarity.

const RED := Vector3(0.49, 0.86, 0.26)
const BEIGE := Vector3(-0.49, 0.86, 0.26)
const RADIO := Vector3(0.73, 0.95, -0.17)
const FAN := Vector3(1.11, 1.06, -0.2)
const DOOR := Vector3(0, 1.25, 8)
const FIELD := "res://sound/field/%s.ogg"
const LINES := "res://sound/vo/%s.ogg"

# Banks feed a short common room and an output ceiling. The voice stays dry.
var _buses: Dictionary = {}
var _tracks: Dictionary = {}
var _cache: Dictionary = {}
var _speech := AudioStreamPlayer.new()
var _ringer: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _vol_weather := 1.0
var _duck := 1.0
var _silence := 0.0
var _muted := false
var _in_title := false
var _ring := ""
var _receiver := ""
var _ring_interval := 0.0
var _horror := 0
var _rain := 0.8
var _power := true
var _fan := true
var _lights := true
var _drip_at := 11.0
var _spout_at := 5.8
var _strain_at := 28.5
var _siren_at := 88.0
var _variant: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 19971116
	_add_bus("output")
	_add_bus("weather", "output")
	_add_bus("room", "output")
	_add_bus("speech", "output")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(_index("output"), limiter)
	var room := AudioEffectReverb.new()
	room.room_size = 0.34
	room.damping = 0.74
	room.predelay_msec = 19.0
	room.wet = 0.105
	AudioServer.add_bus_effect(_index("room"), room)
	_speech.name = "CloseFeed"
	_speech.bus = _buses.speech
	add_child(_speech)
	_loop("roof", "roof")
	_loop("pane", "pane", Vector3(1.6, 1.9, -1.68), 2.4)
	_loop("side", "pane", Vector3(-3.66, 1.65, 0.0), 2.1, 7.3)
	_loop("wind", "wind", Vector3(-3.5, 2.4, -3.7), 4.5)
	_loop("transformer", "transformer", Vector3(0.85, 1.75, 6.5), 1.8)
	_loop("fan", "fan", FAN, 1.05)
	_loop("hum", "hum", Vector3(0.2, 2.68, 1.55), 1.45)
	_loop("line", "line")
	_loop("undertow", "undertow")
	_loop("title", "title")

func _add_bus(channel: String, target := "") -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	_buses[channel] = StringName("HWH_%s_%s" % [get_instance_id(), channel])
	AudioServer.set_bus_name(idx, _buses[channel])
	AudioServer.set_bus_send(idx, &"Master" if target.is_empty() else _buses[target])

func _index(channel: String) -> int:
	return AudioServer.get_bus_index(_buses[channel])

func shutdown() -> void:
	# Stop before tearing down the buses. The mixer thread releases players on its next buffer.
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()

func _exit_tree() -> void:
	for channel in ["speech", "room", "weather", "output"]:
		if _buses.has(channel) and _index(channel) > 0:
			AudioServer.remove_bus(_index(channel))
	_buses.clear()

func _level(channel: String, value: float) -> void:
	AudioServer.set_bus_volume_db(_index(channel), linear_to_db(clampf(value, 0.00001, 1.0)))

func levels(master: float, ambience: float, speech: float) -> void:
	_vol_weather = clampf(ambience, 0.0, 1.0)
	_level("output", master)
	_level("weather", _vol_weather * _duck)
	_level("speech", speech)

func _field(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := FIELD % id
		if not ResourceLoader.exists(path):
			push_warning("Missing station sound %s" % id)
			return null
		_cache[id] = load(path)
	return _cache[id]

func _player(at: Vector3, reach: float, channel: String) -> Node:
	var player
	if at == Vector3.INF:
		player = AudioStreamPlayer.new()
	else:
		player = AudioStreamPlayer3D.new()
		player.position = at
		player.unit_size = reach
		player.max_db = 0.0
		player.panning_strength = 0.77
		player.attenuation_filter_cutoff_hz = 5400.0
		player.attenuation_filter_db = -9.0
	player.bus = _buses[channel]
	add_child(player)
	return player

func _loop(id: String, file: String, at := Vector3.INF, reach := 1.0, offset := 0.0) -> void:
	var stream := _field(file) as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	var player = _player(at, reach, "weather")
	player.name = "Bed_" + id
	player.stream = stream
	player.volume_db = -80.0
	if id != "title":
		player.play(offset)
	_tracks[id] = player

func _mix(id: String, gain: float, delta: float) -> void:
	if _tracks.has(id):
		var player = _tracks[id]
		var previous: float = player.volume_linear
		if absf(previous - gain) > 0.0001:
			player.volume_linear = maxf(0.0001, lerpf(previous, gain, 1.0 - exp(-6.0 * delta)))

func _shot(id: String, gain: float, at := Vector3.INF, reach := 1.0, pitch := 1.0, channel := "room") -> Node:
	var stream := _field(id)
	if stream == null:
		return null
	var player = _player(at, reach, channel)
	player.stream = stream
	player.volume_linear = gain
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	player.play()
	return player

func sync(state: Dictionary) -> void:
	var title: bool = state.get("title", false)
	if title != _in_title and _tracks.has("title"):
		_in_title = title
		if title:
			_tracks.title.play()
	_power = state.get("power", true)
	_lights = state.get("lights", true)
	_fan = state.get("fan", true)
	_horror = int(state.get("horror", 0))
	_rain = clampf(float(state.get("rain", 0.8)), 0.0, 1.0)
	_muted = state.get("silent", false)
	_receiver = state.get("receiver", "")
	var next: String = state.get("ringing", "")
	if next == _receiver:
		next = ""
	if _ring != next:
		_ring = next
		_ring_interval = 0.0
		if is_instance_valid(_ringer):
			_ringer.stop()
			_ringer.queue_free()
		_ringer = null

func voice(id: String) -> float:
	stop_voice()
	var path := LINES % id
	if not ResourceLoader.exists(path):
		push_warning("No recorded take for %s" % id)
		return 0.0
	_speech.stream = load(path)
	_speech.play()
	return _speech.stream.get_length()

func stop_voice() -> void:
	_speech.stop()

func _take(id: String, count: int) -> String:
	var last := int(_variant.get(id, 0))
	var next := (last + _rng.randi_range(1, count - 1)) % count
	_variant[id] = next
	return id + str(next)

func fx(id: String) -> void:
	var natural := _rng.randf_range(0.954, 1.045)
	match id:
		"silence":
			_silence = 7.0
		"thunder":
			var where := Vector3(_rng.randf_range(-9, 9), 4.2, -12.0)
			_shot(_take(id, 3), 0.69, where, 13.0, natural, "weather")
		"knock":
			_shot(id, 1.03, DOOR, 5.5)
		"locked":
			_shot(id, 0.72, DOOR, 2.4)
		"step":
			_shot(_take(id, 4), 0.28, Vector3.INF, 1.0, natural)
		"wet_step":
			_shot(_take(id, 3), 0.58, Vector3(0.3, 0.04, 4.1), 3.0, natural)
		"static", "clear":
			_shot(id, 0.38, RADIO, 2.1, natural)
		"creak":
			_shot(id, 0.47, Vector3(-0.46, 1.2, 4.32), 2.8, natural)
		"breath":
			_shot(id, 0.55)
		"drip":
			_shot(id, 0.32, Vector3(-2.85, 0.1, 2.65), 2.5, natural)
		"siren":
			_shot(id, 0.16, Vector3(-5, 1.5, -5.5), 5.7, natural, "weather")
		"downspout":
			_shot(id, 0.31, Vector3(3.4, 1.7, -1.72), 2.5, natural, "weather")
		"buzz":
			_shot(id, 0.44, Vector3(-0.4, 2.7, 1.62), 2.1, natural)
		"pickup", "hangup", "drawer", "switch":
			_shot(id, 0.47, Vector3.INF, 1.0, natural)
		"key", "paper", "click":
			_shot(id, 0.29, Vector3.INF, 1.0, natural)
		"dial", "beep", "disconnect":
			_shot(id, 0.34)
		_:
			if id.begins_with("dial_"):
				_shot(id, 0.44)
			else:
				push_warning("Unknown station effect %s" % id)

func _process(delta: float) -> void:
	_silence = maxf(0.0, _silence - delta)
	var silent := _muted or _silence > 0
	var target := 0.0 if silent else (0.55 if _speech.playing else 1.0)
	var duration := 0.055 if target < _duck else 0.68
	if absf(_duck - target) > 0.0001:
		_duck = lerpf(_duck, target, 1.0 - exp(-delta/duration))
		_level("weather", _vol_weather * _duck)
	if _tracks.has("title"):
		_mix("title", 0.47 if _in_title else 0.0, delta * (1.0 if _in_title else 0.42))
		if not _in_title and _tracks.title.playing and _tracks.title.volume_linear < 0.0002:
			_tracks.title.stop()
	_mix("roof", 0.28 * _rain, delta)
	_mix("pane", 0.245 * _rain, delta)
	_mix("side", 0.23 * _rain, delta)
	_mix("wind", 0.105 + _rain * 0.19, delta)
	_mix("transformer", 0.17 if _power else 0.0, delta)
	_mix("hum", 0.117 if _power and _lights else 0.0, delta)
	_mix("fan", 0.185 if _power and _fan else 0.0, delta)
	_mix("line", 0.11 if _receiver != "" else 0.0, delta)
	_mix("undertow", minf(_horror, 5) * 0.028, delta)
	_ring_interval -= delta
	if _ring != "" and _ring_interval <= 0:
		var red := _ring == "red"
		_ringer = _shot(_ring, 0.83, RED if red else BEIGE, 2.75) as AudioStreamPlayer3D
		_ring_interval = 5.65 if red else 6.0
	if silent or _speech.playing or _ring != "":
		return
	_drip_at -= delta
	_spout_at -= delta
	_strain_at -= delta
	_siren_at -= delta
	if _drip_at <= 0.0:
		fx("drip")
		_drip_at = _rng.randf_range(5.8, 20.)
	if _spout_at <= 0.0:
		fx("downspout")
		_spout_at = _rng.randf_range(9.3, 26.)
	if _strain_at <= 0.0:
		fx("creak")
		_strain_at = _rng.randf_range(33., 81.)
	if _siren_at <= 0.0:
		if _horror <= 2:
			fx("siren")
		_siren_at = _rng.randf_range(107., 229.)
