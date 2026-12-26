extends Node
## The speaker is a close, centered feed. The bells, weather and hallway use world
## coordinates so turning away changes their direction, never the call's clarity.

signal leak_impact
signal car_passing
signal signature_used(id: String)
signal sound_caption(text: String)

const RED := Vector3(.314,.895,.349)
const BEIGE := Vector3(-.697,.872,-.055)
const LAMP := Vector3(.691,.794,-.14)
const RADIO := Vector3(-.047,.823,-.149)
const RADIO_PANEL := Vector3(-.039,.827,-.067)
const DRAWER := Vector3(0.986, 0.593, 0.57)
const FILES := Vector3(2.21, 0.985, 3.29)
const ARCHIVE := Vector3(2.86, 1.03, 3.29)
const FAN := Vector3(-1.143,1.022,-.258)
const TAPE := Vector3(.373,.837,-.168)
const SURVEY := Vector3(-.34,.773,.322)
const ROOF := Vector3(-.34,3.21,1.46)
const OVERHEAD := Vector3(-.86,2.82,1.84)
const BUCKET := Vector3(-2.738,.274,2.657)
const GUTTER := Vector3(3.4,1.7,-1.72)
const ROAD := Vector3(-5.,1.5,-5.5)
const CLOCK := Vector3(1.528,1.703,-1.60)
const BREAKER := Vector3(3.55, 1.4, 2.64)
const TUBES := Vector3(-0.1, 2.55, 4.9)	# Where the hall begins, over the hook.
const TUBES_GAIN := .2
const DOOR := Vector3(0, 1.25, 8)
const PLATE := preload("res://world/entry_contact.gd").CENTER
const PATCH := Vector3(4.46, 1.45, 6.01)
const SELECTOR := Vector3(2.18, 1.25, 4.77)
const CELLS := Vector3(2.77, 0.89, 7.55)
const UTILITY := ["patch_in", "patch_out", "patch_test", "patch_lift", "slider", "gate", "latch", "brass_drop", "brass_pair"]
const SERVICE := ["rack", "inverter", "threshold", "runner0", "runner1", "runner2"]
const CAMPAIGN_FIELD := "res://sound/campaign/field/%s.ogg"
const FIELD := "res://sound/field/%s.ogg"
const CODA_SCRIPT := "res://sound/coda.json"
const CODA_LINES := "res://sound/coda/%s.ogg"
const LINES := "res://sound/vo/%s.ogg"
const CAMPAIGN_LINES := "res://sound/campaign/vo/%s.ogg"
const TOWN_LINES := "res://sound/town/vo/%s.ogg"
const TOWN_SCRIPT := "res://town/lines.json"
const TOWN_TAKES := "res://sound/town/vo/takes.json"
const CAMPAIGN_SCRIPT := "res://campaign/lines.json"
const MAX_EFFECTS := 20
const RESERVED := ["beige", "beige_once", "red", "knock"]
const SIGNATURES := ["lamp", "cassette", "rewind", "page_down", "pickup", "sit", "rise"]
# Timers only advance during ordinary work. A queue on the shift clock would
# release several minutes of missed details together after a standby jump.
const GUTTER_RETURN := 25.6
const FIRST_DETAIL := {"downspout":5.8, "bearing":26., "bleed":61., "siren":93., "ceiling":126.}
const DETAIL_INTERVALS := {
	"downspout":Vector2(24.,55.), "bearing":Vector2(93.,177.), "bleed":Vector2(181.,311.),
	"siren":Vector2(166.,279.), "ceiling":Vector2(203.,339.)
}
const DETAIL_TEXT := {
	"downspout":"[ Water knocks in the gutter. ]", "bearing":"[ The desk fan rattles. ]",
	"bleed":"[ A hiss from the desk radio. ]", "siren":"[ A distant siren. ]",
	"ceiling":"[ A low scrape overhead. ]"
}
const CHAIR_AT := 1.64
const CHAIR_VOICE_AT := 2.45
const DEFAULT_CHAIR := Vector3(-.732,.43,1.671)
const BEYOND := Vector3(0,1.32,8.65)
## The warning from the red line, once more, with a door in between.
const OUTSIDE := "self_door_0"
const MEMORY_NAMES := {
	"lamp":"a switch snaps", "cassette":"a key clicks down", "rewind":"a reel whirs",
	"page_down":"a page turns", "pickup":"a receiver lifts", "sit":"a chair creaks",
	"rise":"casters roll"
}
# What stays on a line after the last voice. A telephone has only its own
# hiss. An open radio brings in the rain at the other end.
const OPEN_LINE := {"phone":{"line":.11}, "radio":{"line":.055, "side":.085}}
const RELEASE := {"phone":["hangup",.47], "radio":["clear",.38]}
# On a dead line something ticks at the other end, a little slower than a
# clock would. The recording has it twice. The first one after it comes here.
const DEAD_BEAT := 1.08
const DEAD_NEXT := .32

# Banks feed a short common room and an output ceiling. The voice stays dry.
var _buses: Dictionary = {}
var _tracks: Dictionary = {}
var _cache: Dictionary = {}
var _score := preload("res://sound/underscore.gd").new()
# The other end of a line that nobody has hung up.
var far := preload("res://sound/far_end.gd").new()
# The places outside the station, and the loudspeaker of the telephone.
var there := preload("res://sound/out_there.gd").new()
var _home := 1.	# None of the room is heard in a place.
var _takes = null
var _made_for := {}
var _cues := {}
var _reading := {}	# Seconds that the words in brackets need.
var aboard := 0		# How many sit in the truck with her.
var _shaking := 0.
var _act := ""
var _handset := AudioStreamPlayer.new()
# The visitor reuses a single moving source. The two halves share a timeline,
# including when the listener ends the peephole view during the silence.
var _local := AudioStreamPlayer3D.new()
var _speech = _handset
var _chair := DEFAULT_CHAIR
var _creak: AudioStreamPlayer3D
var _chair_heard := false
var _muffled := false
var _brief_quiet := false
var _recall: Array = []
var _recall_at := 0.
var _recall_here := false
var _recall_players: Array = []
var _ringer: AudioStreamPlayer3D
var _rumble: AudioStreamPlayer3D
var _wax: AudioStreamPlayer3D
var _drag: AudioStreamPlayer
var _hand := 0.
var _dead := false
var _dead_at := DEAD_NEXT
var _patrol: AudioStreamPlayer3D
var _patrol_age := -1.0
var _dialtone := AudioStreamPlayer.new()
var _transport: AudioStreamPlayer3D
var _tuning: AudioStreamPlayer3D
var _retune := 0.
var _contact := ""
var _contact_frame := -1
var _reflections := AudioEffectReverb.new()
var _last_time := -1.0
var _listener_override := Vector3.INF
var _tape_takes: Dictionary = {}
var _loaded_routes := false
var _hall := 0.0
var _service := false
var _inside_service := 0.0
var _patch_load := 0
var _water := 0.0
var _motor := 1.0
var _swing := 0.0
var _spooling := 0.0
var _carrier := 0.0
var _rng := RandomNumberGenerator.new()
var _vol_weather := 1.0
var _voice_enabled := true
var _duck := 1.0
var _waiting := false	# The line is open, and nobody says a word.
var _stopped := false
var _silence := 0.0
var _live_warning := false
var _muted := false
var _in_title := false
var _ring := ""
var _receiver := ""
var _ring_interval := 0.0
var _peal := 0.0
var _once := false
var _ring_call := ""
var _ring_count := 0
var _covered := false
var _horror := 0
var _rain := 0.8
var _power := true
var _breath := 0.
var _fan := true
var _lights := true
var _cabinet := false
var _drip_at := 11.0
var _detail_at := FIRST_DETAIL.duplicate()
var _detail_rest := 0.
var _detail: AudioStreamPlayer3D
var _door_age := -1.0
var _returning := false
var _introduced := {}
var _held := false
var _occupied := false
var _open := ""
var _open_age := 0.
var _feeds := {}
var _alone := false
# How much of the room is left. The closing music does not fall back with it.
var _presence := 1.0
var _recovery := .68
var _variant: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 19971116
	_add_bus("output")
	_add_bus("weather", "output")
	_add_bus("room", "output")
	_add_bus("speech", "output")
	_add_bus("wire", "speech")
	_strand()
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(_index("output"), limiter)
	_reflections.room_size = 0.34
	_reflections.damping = 0.74
	_reflections.predelay_msec = 19.0
	_reflections.wet = 0.105
	AudioServer.add_bus_effect(_index("room"), _reflections)
	_dialtone.name = "DialTone"
	_dialtone.bus = _buses.room
	_dialtone.stream = _field("dial")
	_dialtone.volume_linear = 0.24
	if _dialtone.stream:
		_dialtone.stream.loop = true
	add_child(_dialtone)
	_speech.name = "CloseFeed"
	_speech.bus = _buses.speech
	add_child(_speech)
	_local.name = "ThroughDoor"
	_local.bus = _buses.speech
	_local.panning_strength = .9
	_muffle(false)
	add_child(_local)
	_loop("roof", "roof", ROOF, 2.62)
	_loop("pane", "pane", Vector3(1.6, 1.9, -1.68), 2.4)
	_loop("side", "side", Vector3(-3.66, 1.65, 0.0), 2.1)
	_loop("wind", "wind", Vector3(-3.5, 2.4, -3.7), 4.5)
	_loop("transformer", "transformer", Vector3(0.85, 1.75, 6.5), 1.8)
	_loop("fan", "fan", FAN, 1.05)
	_loop("reel", "reel", TAPE, 1.24)
	_loop("hum", "hum", Vector3(0.2, 2.68, 1.55), 1.45)
	_loop("line", "line")
	_loop("undertow", "undertow")
	_loop("title", "title")
	_score.setup(self, _buses.weather)
	far.name = "FarEnd"
	far.bus = _buses.wire
	add_child(far)
	add_child(there)
	there.setup(self)

func _add_bus(channel: String, target := "") -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	_buses[channel] = StringName("HWH_%s_%s" % [get_instance_id(), channel])
	AudioServer.set_bus_name(idx, _buses[channel])
	AudioServer.set_bus_send(idx, &"Master" if target.is_empty() else _buses[target])

# A carbon capsule lying on its back, and the wire behind it. The voices were
# recorded through theirs. Only what goes on behind them comes this way.
func _strand() -> void:
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 320.
	low.resonance = .5
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 2900.
	high.resonance = .5
	high.db = AudioEffectFilter.FILTER_12DB
	for effect in [low, high]:
		AudioServer.add_bus_effect(_index("wire"), effect)

func _index(channel: String) -> int:
	return AudioServer.get_bus_index(_buses[channel])

func shutdown() -> void:
	if _stopped:
		return
	_stopped = true
	_drop_line()
	far.close()
	there.close()
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()
			player.stream = null
	_cache.clear()

func drain() -> void:
	# Playback cleanup runs on the audio clock. A SceneTree timer can run out
	# inside one mixer block under fixed FPS or an accelerated simulation.
	shutdown()
	var tree := get_tree()
	if not tree:
		return
	var start := Time.get_ticks_usec()
	var last_mix := start
	var ticks := 0
	while true:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var mixed_at := now - int(AudioServer.get_time_since_last_mix() * 1000000.)
		if mixed_at - last_mix > 1000:
			last_mix = mixed_at
			ticks += 1
		# Leave time for the last fade, stream release and main-thread cleanup.
		if ticks >= 5 and now - start >= 240000:
			break
		# A disconnected driver must not prevent the application from closing.
		if now - start > 1400000:
			break
		if OS.has_feature("editor") and Engine.get_frames_per_second() > 160:
			OS.delay_msec(1)
	await tree.process_frame

func _exit_tree() -> void:
	for channel in ["dash", "seat", "held", "cans", "shoulder", "horn", "wall", "set", "there", "sky", "wire", "speech", "room", "weather", "output"]:
		if _buses.has(channel) and _index(channel) > 0:
			AudioServer.remove_bus(_index(channel))
	_buses.clear()

func _level(channel: String, value: float) -> void:
	AudioServer.set_bus_volume_db(_index(channel), linear_to_db(clampf(value, 0.00001, 1.0)))

func levels(master: float, ambience: float, speech: float, effects := 1.0) -> void:
	_vol_weather = clampf(ambience, 0.0, 1.0)
	_voice_enabled = master > 0. and speech > 0.
	_level("output", master)
	_level("weather", _vol_weather * _duck)
	_level("speech", speech)
	_level("room", effects)

func _field(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := (CAMPAIGN_FIELD if id in UTILITY or id in SERVICE else FIELD) % id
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
	if not stream.loop:
		stream.loop = true
	var player = _player(at, reach, "weather")
	player.name = "Bed_" + id
	player.stream = stream
	player.volume_db = -80.0
	if id not in ["title", "reel", "line", "undertow"] and id not in SERVICE:
		player.play(offset)
	_tracks[id] = player

func _mix(id: String, gain: float, delta: float) -> void:
	gain *= _presence * (1. if id == "title" else _home * there.left(id))
	if _tracks.has(id):
		var player = _tracks[id]
		var previous: float = player.volume_linear
		if gain <= 0.0 and previous < 0.0002:
			if player.playing:
				player.stop()
			return
		if gain > 0.0 and not player.playing:
			player.play()
		if absf(previous - gain) > 0.0001:
			player.volume_linear = maxf(0.0001, lerpf(previous, gain, 1.0 - exp(-6.0 * delta)))

static func _family(id: String) -> String:
	if id.begins_with("drip"):
		return "drip"
	if id.begins_with("dial_") and id != "dial_key":
		return "digit"
	if id.begins_with("lino") or id.begins_with("runner") or id.begins_with("step"):
		return "footfall"
	return id

func _reserve_effect(family: String) -> void:
	# The audio device runs at wall speed even during a fast-forward or a
	# burst of gamepad input. Retire older repeats before opening another
	# decoder. Calls and the knock never compete with these sounds for slots.
	var count := 0
	var matching := 0
	var first: Node
	var oldest_match: Node
	for child in get_children():
		if not child.has_meta("transient") or child.is_queued_for_deletion():
			continue
		var group: String = child.get_meta("transient")
		if group == family:
			matching += 1
			if not oldest_match:
				oldest_match = child
		if group not in RESERVED:
			count += 1
			if not first:
				first = child
	var limit := 1 if family in RESERVED or family in ["digit","bus_pin"] else 3
	var old: Node
	if matching >= limit:
		old = oldest_match
	elif family not in RESERVED and count >= MAX_EFFECTS:
		old = first
	if old:
		old.stop()
		old.queue_free()

func _shot(id: String, gain: float, at := Vector3.INF, reach := 1.0, pitch := 1.0, channel := "room") -> Node:
	var stream := _field(id)
	if stream == null:
		return null
	var family := _family(id)
	_reserve_effect(family)
	var player = _player(at, reach, channel)
	player.stream = stream
	player.volume_linear = gain
	player.pitch_scale = pitch
	player.set_meta("transient", family)
	player.finished.connect(player.queue_free)
	player.play()
	return player

func _listener() -> Vector3:
	if _listener_override != Vector3.INF:
		return _listener_override
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else Vector3(0, 1.5, 1.2)

func reset_timeline() -> void:
	# A loaded save can land on the same second, or even ahead of this one.
	# Keep steady weather, clear actions and prime the next sync as a fresh room.
	_last_time = -1.
	_door_age = -1.
	_receiver = ""
	_ring_interval = 0.
	_ring_call = ""
	_ring_count = 0
	_covered = false
	stop_memory()
	_stop_detail()
	_detail_at = FIRST_DETAIL.duplicate()
	_detail_rest = 0.
	_drip_at = 11.
	_introduced.clear()
	stop_voice()
	there.pipe.closes()
	for player in get_children():
		if player.has_meta("transient") and not player.is_queued_for_deletion():
			player.stop()
			player.queue_free()
	_drop_line()
	far.close()
	_recovery = .68
	_dialtone.stop()
	_contact = ""
	_tuning = null
	_retune = 0.
	_transport = null
	_ringer = null
	_rumble = null
	_wax = null
	_drag = null
	_hand = 0.
	_dead = false
	_once = false
	_ring = ""
	_pass_car(-1.0, Vector3.ZERO)
	_score.reset()
	_silence = 0.0
	_spooling = 0.0
	_carrier = 0.0

# A twelve-second pass in the middle of the actual twenty-second drive.
# The driver uses station time for movement. Seeking on a load or a jump in
# standby keeps the radio chirp at the window without firing it a second time.
func _pass_car(age: float, origin: Vector3) -> void:
	if age < 4.0 or age >= 16.0:
		if _patrol_age >= 0.0:
			_patrol.stop()
			_patrol_age = -1.0
		return
	if not _patrol:
		_patrol = _player(origin, 10.75, "weather")
		_patrol.name = "Patrol"
		_patrol.stream = _field("cruiser")
		_patrol.volume_linear = 0.69
		_patrol.panning_strength = 1.2
	_patrol.position = origin
	if age < _patrol_age or age - _patrol_age > 0.5:
		_patrol.play(age - 4.0)
	if _patrol_age < 6.8 and age >= 6.8 and age <= 11.0:
		car_passing.emit()
	_patrol_age = age

func sync(state: Dictionary) -> void:
	if _stopped:
		return
	if _wax and not state.get("field_view",false):
		_lift_pencil()
	_chair = state.get("operator_chair", DEFAULT_CHAIR)
	_brief_quiet = state.get("audio_quiet", false)
	_held = state.get("director_memory", {}).get("hold", 0.) > 0.
	# The whole drive counts, not only the seconds in which the car is heard.
	_occupied = (not state.get("watching", true) or state.get("radio_playing", false) or
		state.get("tape_playing", false) or state.get("patrol_elapsed", -1.0) >= 0.0)
	_listener_override = state.get("listener_position", Vector3.INF)
	var title: bool = state.get("title", false)
	var now := float(state.get("time", _last_time))
	if now < _last_time or title != _in_title:
		reset_timeline()
	elif _last_time >= 0 and now - _last_time < 0.75:
		# Out there nobody hears it.
		if _power != state.get("power", true) and state.get("place", "") == "":
			if there.pipe.on and _power:
				there.lights_out(BREAKER)
				_breath = 1.
			else:
				_shot("breaker", 0.59, BREAKER, 2.3)
		# A hurried clock would rattle. Once it is back in its beat it carries
		# through the rain as far as her chair, until she moves.
		var listening: bool = state.get("clock_heard", false)
		if now >= 960.0 and int(now) != int(_last_time) and not state.get("hurried", false) and \
				_listener().distance_to(CLOCK) < (3.4 if listening else 2.45):
			_shot("tick", (0.9 if listening else 0.079) * there.left("clock"), CLOCK, 1.12, 1.05 if int(now) % 2 == 0 else 0.95, "weather")
	_pass_car(-1.0 if title else state.get("patrol_elapsed", -1.0), state.get("patrol_position", Vector3.ZERO))
	_score.sync(state)
	_service = state.get("campaign", false) and not title
	if _service:
		if not _tracks.has("rack"):
			_loop("rack", "rack", Vector3(4.42, 0.54, 6.01), 1.08)
			_loop("inverter", "inverter", CELLS, 1.33)
			_loop("threshold", "threshold", Vector3(0, 0.05, 8.21), 1.91)
		var connections: Array = state.get("patch", [])
		_patch_load = clampi(connections.size() - connections.count(0), 0, 6)
		_water = smoothstep(3.3, 7.91, float(state.get("context", {}).get("water", 0.)))
	var loaded := _last_time < 0.
	_last_time = now
	if title != _in_title and _tracks.has("title"):
		_in_title = title
		if title:
			_tracks.title.play()
	_power = state.get("power", true)
	_lights = state.get("lights", true)
	_cabinet = state.get("cabinet", false)
	_fan = state.get("fan", true)
	_horror = int(state.get("horror", 0))
	_rain = clampf(float(state.get("rain", 0.8)), 0.0, 1.0)
	there.place = "" if title else state.get("place", "")
	there.away = there.place != ""
	there.yard = there.away and state.get("grounds", false)
	there.echo = state.get("echo", -1.)
	# In the new night the second hand stands at 50 and trembles once a second.
	var hand := float(state.get("second_hand", 0.))
	if hand > 50.2 and _shaking <= 50.2 and hand < 50.7 and not there.away and not title:
		there.twitch()
	_shaking = hand
	var night: Dictionary = state.get("context", {})
	there.pipe.on = state.has("place") and not title
	aboard = night.get("aboard", []).size() if night.get("aboard", []) is Array else 0
	_finale(night.get("finale", "") if there.pipe.on else "")
	var fixed: bool = state.get("pipe_fixed", night.get("pipe_fixed", false))
	if fixed and not there.pipe.fixed and there.yard and not loaded:
		there.pipe.clips()
	there.pipe.fixed = fixed
	var lifted: bool = there.yard and night.get("box", "") == "lifted"
	if there.pipe.box and not lifted:
		there.pipe.hangs_up()
	there.pipe.box = lifted
	there.ringing = there.pipe.on and night.get("box", "") == "ringing"
	# The story says when. He holds his key down, and does not speak yet.
	var open: bool = there.pipe.on and night.get("open_line", false)
	if open and not _waiting:
		fx("radio_key")
		there.opens()
	_waiting = open
	there.pipe.still = there.pipe.on and not there.away and night.get("finale", "") in ["shut", "still"]
	_muted = state.get("silent", false)
	_receiver = state.get("receiver", "")
	if _receiver == "" and far.place != "":
		far.close()
	if _receiver != "beige" and _dialtone.playing:
		_dialtone.stop()
	_dead = _receiver == "beige" and state.get("dead_air", false)
	var next: String = state.get("ringing", "")
	if next == _receiver:
		next = ""
	var call: String = state.get("pending_red","") if next=="red" else ""
	var covered: bool = next=="red" and call!="" and state.get("covered",false)
	var once: bool = next=="beige" and state.get("ring_once",false)
	if _ring != next or call != _ring_call or (_covered and not covered) or once != _once:
		_ring = next
		_once = once
		_ring_call = call
		_ring_count = 0
		# A save can be loaded halfway through a ring that ends by itself.
		# Its bell keeps the beat, so the last burst is never cut short.
		var age: float = state.get("ring_age", 0.0)
		var beat := 5.65 if next=="red" else 6.0
		_ring_interval = beat-fmod(age,beat) if age >= 1.0 else 0.0
		if once and age >= 1.0: _ring_interval = INF
		if is_instance_valid(_ringer):
			_ringer.stop()
			_ringer.queue_free()
		_ringer = null
	_covered = covered
	if _ring != "" or _receiver != "" or _muted or title:
		stop_memory()
	if is_instance_valid(_detail) and (_protected(_returning) or not _available(_detail.get_meta("transient"))):
		_stop_detail()
	_door_weather(float(state.get("threshold_age", -1.)))

static func campaign_take(id: String) -> bool:
	return id.length() > 3 and id[0] == "c" and id[1] in ["2", "3", "4", "5", "6"] and id[2] == "_"

static func take_path(id: String) -> String:
	if id.begins_with("coda_"):
		return CODA_LINES % id
	if id == OUTSIDE:
		return LINES % "self_0"
	if id.begins_with("t_"):
		return TOWN_LINES % id
	return (CAMPAIGN_LINES if campaign_take(id) else LINES) % id

func is_tape(id: String) -> bool:
	if not campaign_take(id):
		return id.begins_with("handover_") or id.begins_with("archive_")
	if not _loaded_routes:
		_loaded_routes = true
		if FileAccess.file_exists(CAMPAIGN_SCRIPT):
			var lines = JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_SCRIPT))
			if lines is Dictionary:
				for scene in lines:
					for i in range(lines[scene].size()):
						if lines[scene][i].get("channel", "") == "tape":
							_tape_takes["%s_%d" % [scene, i]] = true
	return _tape_takes.has(id)

## Who speaks, and through what, is only known in the night that leaves the
## station. Everywhere else a voice is at her ear, or where its line belongs.
##
## Last means that the same person does not go on after this line.
func voice(id: String, who := "", channel := "", last := true) -> float:
	if _stopped:
		return 0.0
	stop_memory()
	_stop_detail()
	stop_voice(who == "Voice")
	# Her own voice comes out of nothing. It is where she is.
	var hers := who == "You" and id.begins_with("t_")
	var way: Dictionary = there.route(channel, recorded_for(id)) if channel != "" and not hers else {}
	if id.begins_with("t_"):
		there._after(id.trim_prefix("t_").left(id.trim_prefix("t_").rfind("_")))
	if who == "Voice":
		there.pipe.begins(id, way if way else there.route("phone"), last, said(id))
	elif who != "" and who != "You":
		there.pipe.answered(channel)
	var path := take_path(id)
	var cue := cue_of(id)
	if cue != "" and not ResourceLoader.exists(path):
		if there.ABOUT.has(cue) or there.THINGS.has(cue):
			return maxf(there.about(cue), _reading.get(id, 0.))
		path = there.on_the_wire(cue)
	if not ResourceLoader.exists(path):
		# The lines of that night are recorded last. Until then they are read.
		if not id.begins_with("t_"):
			push_warning("No recorded take for %s" % id)
		return 0.0
	# A source checkout can have a valid remap but no imported stream.
	# Keep captions and the simulation on their authored clocks then.
	var recording := ResourceLoader.load(path) as AudioStream
	if recording == null:
		push_warning("No recorded take loaded for %s" % id)
		return 0.0
	# Neither a tuning burst nor a rewind should follow a caller onto the line.
	_stop_effect(_tuning)
	_retune = 0.
	var tape := is_tape(id)
	if not tape:
		_stop_effect(_transport)
	if id == "behind_0":
		_local.position = BEYOND
		_chair_heard = false
		_speech = _local
		_spooling = 0.0
		_carrier = 0.0
	elif id == OUTSIDE:
		_local.position = BEYOND
		_muffle(true)
		_speech = _local
		_spooling = 0.0
		_carrier = 0.0
	elif way and way.at != Vector3.INF:
		_speech = there.speaker(way)
		_spooling = 0.0
		_carrier = 0.0
	elif who == "Voice" or hers or channel in ["local", "door", "loudspeaker"]:
		# He comes without the hiss of a line, and so does anybody in the room.
		_spooling = 0.0
		_carrier = 0.0
	elif id == "coda_present_0":
		_spooling = 0.0
		_carrier = 0.0
	elif tape:
		_spooling = 0.42
		_carrier = 0.0
	else:
		_carrier = 0.39
		_spooling = 0.0
	var scene := id.trim_prefix("t_").left(id.trim_prefix("t_").rfind("_"))
	if _speech == _handset:
		_handset.bus = there.bus("held" if there.out_of_both(scene) else way.bus) if way else _buses.speech
		_handset.volume_linear = (.55 if there.out_of_both(scene) else way.gain) if way else 1.
	_speech.stream = recording
	if way and there.beside(way, recording, scene):
		# Two players of one recording have to begin in the same block of the mixer.
		AudioServer.lock()
		_speech.play()
		there.beside_starts()
		AudioServer.unlock()
	else:
		_speech.play()
	var duration := recording.get_length()
	if id == "self_0" and _receiver == "red":
		# Waiting before answering must not spoil the three-second gap.
		_live_warning = true
		_silence = maxf(_silence, duration + 4.6)
	# What stands in brackets has to be read as well.
	return maxf(duration, _reading.get(id, 0.)) if cue != "" else duration

## How long the recording of a line is, for somebody else who plays it.
func length(id: String) -> float:
	var path := take_path(id)
	var recording := load(path) as AudioStream if ResourceLoader.exists(path) else null
	return recording.get_length() if recording else 0.

## Where his last word ends in the recording of a line, in seconds. 0 if nobody
## has written it down.
func said(id: String) -> float:
	if _takes == null:
		var listing = JSON.parse_string(FileAccess.get_file_as_string(TOWN_TAKES)) if FileAccess.file_exists(TOWN_TAKES) else {}
		_takes = listing if listing is Dictionary else {}
	return float(_takes.get(id, _takes.get(id.trim_prefix("t_"), {})).get("said", 0.))

## What a line of the new night was recorded for: "phone", "door", "local" ...
## Everything older was made for a receiver.
func recorded_for(id: String) -> String:
	if _made_for.is_empty():
		_made_for[""] = ""
		var script = JSON.parse_string(FileAccess.get_file_as_string(TOWN_SCRIPT)) if FileAccess.file_exists(TOWN_SCRIPT) else {}
		if script is Dictionary:
			for scene in script:
				for i in script[scene].size():
					var row: Dictionary = script[scene][i]
					var line: String = row.get("id", "t_%s_%d" % [scene, i])
					_made_for[line] = row.get("channel", "")
					if row.get("cue", "") != "":
						_cues[line] = row.cue
						_reading[line] = clampf(str(row.get("text", "")).length() / 19., 1.5, 5.)
	return _made_for.get(id, "phone")

## The name of the sound that stands in square brackets in this line, or "".
func cue_of(id: String) -> String:
	if not id.begins_with("t_"):
		return ""
	recorded_for(id)
	return _cues.get(id, "")

## The rain stops, and what is left is a clock that goes. Then nothing is.
func _finale(now: String) -> void:
	if now == _act:
		return
	_act = now
	if now == "dawn":
		only("clock", 7.)
	elif now == "black":
		only("", 2.5)
	elif there._still > 0.:
		back(5.)

## See out_there.gd. What is heard while the screen is black, in seconds.
func travel(way: String) -> float:
	return 0. if _stopped else there.travel(way)

func bridge_goes(seconds := 9.) -> void:
	if not _stopped:
		there.bridge(seconds)

## Down to one remaining sound, and back.
func only(what: Variant = "", seconds := 4.) -> void:
	there.only(what, seconds)

func back(seconds := 6.) -> void:
	there.back(seconds)

func _muffle(on: bool) -> void:
	# The visitor is mixed on the recording, distance and all. The whisper
	# was made for a receiver, so the wood and the hall are put on here.
	_muffled = on
	_local.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE if on else AudioStreamPlayer3D.ATTENUATION_DISABLED
	_local.attenuation_filter_cutoff_hz = 2230. if on else 5000.
	_local.attenuation_filter_db = -16. if on else 0.
	_local.unit_size = 7.1 if on else 10.
	_local.volume_linear = .56 if on else 1.
	_local.max_db = -5. if on else 3.

func stop_voice(he_goes_on := false) -> void:
	_live_warning = false
	if not he_goes_on:
		there.pipe.ends()
	_speech.stop()
	there.alone_again()
	_speech = _handset
	if _muffled:
		_muffle(false)
	if is_instance_valid(_creak):
		_creak.stop()
		_creak.queue_free()
	_creak = null

func voice_elapsed() -> float:
	# With no audible device the caption timer owns the line. A silent
	# device can still report a playing stream with a frozen position.
	if _stopped or not _voice_enabled or not _speech.playing:
		return -1.
	if AudioServer.is_bus_mute(0) or AudioServer.is_bus_mute(_index("output")) or AudioServer.is_bus_mute(_index("speech")):
		return -1.
	return _speech.get_playback_position()

func visitor_elapsed() -> float:
	if _speech != _local or _muffled or not _local.playing:
		return -1.
	return _local.get_playback_position()

func _visitor() -> void:
	var elapsed := visitor_elapsed()
	if elapsed < CHAIR_AT:
		return
	# Move only in the breath of silence. The first phrase carries the sound
	# of the door on its recording. The second bypasses the room reverb.
	_local.position = _chair + Vector3.UP * .81
	if not _chair_heard:
		_chair_heard = true
		if elapsed < CHAIR_VOICE_AT-.55:
			_creak = _shot("spindle", .45, _chair, 7.3)

func stop_memory() -> void:
	for player in _recall_players:
		if is_instance_valid(player) and not player.is_queued_for_deletion():
			player.stop()
			player.queue_free()
	_recall_players.clear()
	_recall.clear()
	_recall_at = 0.

func memory_playing() -> bool:
	if not _recall.is_empty():
		return true
	for player in _recall_players:
		if is_instance_valid(player) and not player.is_queued_for_deletion() and player.playing:
			return true
	return false

func play_memory(sequence: Array, entered: bool) -> bool:
	# Never dispatch these sounds back through fx(). The echo must not write
	# another signature, move equipment, alter a telephone, or spool a tape.
	if _stopped or _speech.playing or _ring != "" or _receiver != "" or _in_title or _muted or _silence > 0.:
		return false
	if sequence.size() < 2 or sequence.size() > 4 or memory_playing():
		return false
	var pending := []
	var first := 0.
	var last := -1.
	for entry in sequence:
		if not entry is Dictionary or entry.get("id") not in SIGNATURES:
			return false
		if typeof(entry.get("at")) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var time := float(entry.at)
		if pending.is_empty():
			first = time
		var at := time-first
		if not is_finite(at) or at <= last or at > 5.:
			return false
		last = at
		pending.append({"id":entry.id, "at":at})
	stop_memory()
	_stop_detail()
	_recall = pending
	_recall_here = entered
	_memory_tick(0.)
	return true

func _memory_tick(delta: float) -> void:
	_recall_at += delta
	while not _recall.is_empty() and _recall[0].at <= _recall_at:
		var entry: Dictionary = _recall.pop_front()
		var origin := _chair if _recall_here else BEYOND
		var gain := .46 if _recall_here else .32
		var source := _shot(entry.id, gain, origin, 7.1) as AudioStreamPlayer3D
		if source:
			_recall_players.append(source)
			# Standing against the bolt must not turn a distant sound into a hit.
			source.max_db = -4.5 if _recall_here else -7.5
			if not _recall_here:
				source.attenuation_filter_cutoff_hz = 2230.
				source.attenuation_filter_db = -16.
			var place := "At the desk" if _recall_here else "Beyond the door"
			sound_caption.emit("[ %s, %s. ]" % [place, MEMORY_NAMES[entry.id]])

## Some endings leave a caller waiting. The voice stops and the line stays, on
## the caller's own channel, until the operator lets go of it. On the last
## picture the room falls back, whether or not there is a line in front of it.
func hold_line(kind: String, alone := false) -> void:
	if _stopped:
		return
	if _open == "" and OPEN_LINE.has(kind):
		_drop_line()
		_open = kind
		_open_age = 0.
		for id in OPEN_LINE[kind]:
			var feed := _player(Vector3.INF, 1., "speech")
			feed.name = "Open_" + id
			feed.stream = _field(id)
			feed.volume_linear = .0001
			feed.play()
			_feeds[feed] = OPEN_LINE[kind][id]
	_alone = alone

## The receiver is at the ear, wherever the operator was last standing. Room,
## line and score all stop with the click. The room is slow to come back.
func let_go() -> void:
	_alone = false
	_recovery = 2.4
	if _open == "":
		return
	_shot(RELEASE[_open][0], RELEASE[_open][1])
	_open = ""
	_silence = maxf(_silence, 2.1)

## The last page has no shift behind it to sync. It rings the red set itself,
## and somebody takes it off the hook.
func ring_red() -> void:
	if _stopped:
		return
	_stop_effect(_ringer)
	_ringer = _shot("red", .83, RED, 2.75) as AudioStreamPlayer3D

func lift_red() -> void:
	_stop_effect(_ringer)
	_ringer = null
	fx("pickup", "red")
	hold_line("phone")

func _drop_line() -> void:
	for feed in _feeds:
		_stop_effect(feed)
	_feeds.clear()
	_open = ""
	_alone = false

func _line_frame(delta: float) -> void:
	if _feeds.is_empty():
		return
	if _open == "":
		var left := 0.
		for feed in _feeds:
			feed.volume_linear = move_toward(feed.volume_linear, 0., delta*.8)
			left += feed.volume_linear
		if left <= 0.:
			_drop_line()
		return
	_open_age += delta
	# An ear settles on a steady hiss and stops hearing it. This one rises and
	# falls about as slowly as somebody at rest. Nothing is ever said on it.
	var drift := db_to_linear(1.15*sin(_open_age*1.35) + .6*sin(_open_age*.47))
	for feed in _feeds:
		feed.volume_linear = lerpf(feed.volume_linear, _feeds[feed]*drift, 1.-exp(-3.*delta))

func _speaking() -> bool:
	# Bridge the short gaps between consecutive recordings on one circuit.
	return _speech.playing or _carrier > 0. or _spooling > 0.

func thunder_at(origin: Vector3) -> void:
	if _stopped or _muted or _brief_quiet or _silence > 0. or memory_playing() or _speech == _local or _alone:
		return
	var gain := .17 if _speaking() else .69
	if there.away and not there.yard:
		# The same storm stands over the whole town.
		origin += _listener() - Vector3(0., 1.51, 1.2)
		if there.echo >= 0.: gain *= .6
	# Where the rain holds its breath, the storm does too.
	gain = maxf(.0001, gain*there.left("rain"))
	_rumble = _shot(_take("thunder",3), gain, origin, 13., _rng.randf_range(.954,1.045), "weather")

func _soften_thunder(delta: float, quiet: bool, speaking: bool) -> void:
	# The sound can have started several seconds before a call. Pull the tail
	# down smoothly and let it die there, even if the player skips the line.
	if not is_instance_valid(_rumble) or not _rumble.playing:
		return
	var gain := .045 if quiet else (.17 if speaking else .69) * _presence
	gain = maxf(.0001, gain*there.left("rain"))
	if _rumble.volume_linear > gain:
		_rumble.volume_linear = lerpf(_rumble.volume_linear, gain, 1. - exp(-delta/.047))

func _take(id: String, count: int, first := 0) -> String:
	var last := int(_variant.get(id, 0))
	var next := (last + _rng.randi_range(1, count - 1)) % count
	_variant[id] = next
	return id + str(first+next)

func _stop_effect(player) -> void:
	if is_instance_valid(player) and not player.is_queued_for_deletion():
		player.stop()
		player.queue_free()

## The red pencil on the page of the log. It scratches while the hand moves and
## no longer, and as fast as the hand does.
func stroke(speed: float) -> void:
	_hand = 0. if _stopped else maxf(0., speed)
	if _hand <= 0. or is_instance_valid(_drag):
		return
	_drag = _shot("wax_line", .0001, Vector3.INF, 1., .9) as AudioStreamPlayer
	if _drag:
		_drag.stream.loop = true
		_drag.seek(_rng.randf_range(0., 1.6))

func _drag_frame(delta: float) -> void:
	if not is_instance_valid(_drag):
		return
	var gain := 0. if _hand <= 0. else (.30 if _speaking() else .47)*clampf(.42 + .47*_hand, 0., 1.15)
	_drag.volume_linear = lerpf(_drag.volume_linear, gain, 1. - exp(-delta/.018))
	if _hand > 0.:
		_drag.pitch_scale = lerpf(_drag.pitch_scale, .80 + .21*_hand, 1. - exp(-delta/.05))
	elif _drag.volume_linear < .004:
		_stop_effect(_drag)
		_drag = null

func _lift_pencil() -> void:
	_stop_effect(_wax)
	_wax = null

func _tune(contact: String, pitch: float) -> void:
	# A flat panel only submits "static". Treat consecutive switches during
	# one open-channel interval as retunes, even after a short burst ends.
	var changing := contact in ["radio_knob", "radio_preset"] or _retune > 0.
	_stop_effect(_tuning)
	if _speaking():
		return
	_retune = .95
	var id := _take("squelch", 3) if changing else "static"
	var gain := .26 if changing else .38
	_tuning = _shot(id, gain if _ring == "" else gain*.35, RADIO, 2.1, pitch)

func fx(id: String, instrument := "") -> void:
	if _stopped:
		return
	# The physical desk emits a switch contact immediately before it submits
	# its command. Consume that contact once. Flat controls submit only the
	# command and need their own switch. Never wait for another input frame.
	var frame := Engine.get_process_frames()
	var contact := _contact if _contact_frame == frame else ""
	_contact = id if id in ["dial_key", "radio_knob", "radio_preset"] else ""
	_contact_frame = frame
	if _wax and id in ["wax","bus_pin","click","paper","page_down"]:
		_lift_pencil()
	if id in SIGNATURES:
		stop_memory()
		signature_used.emit(id)
	var natural := _rng.randf_range(0.954, 1.045)
	if id == "hangup" or _family(id) == "digit":
		_dialtone.stop()
	if id in ["pickup", "hangup"]:
		_stop_effect(_tuning)
		_retune = 0.
	if id in ["pickup", "cassette", "rewind", "cassette_stop"]:
		_stop_effect(_transport)
	match id:
		"silence":
			_stop_detail()
			_silence = 7.0
		"thunder":
			var where := Vector3(_rng.randf_range(-9, 9), 4.2, -12.0)
			thunder_at(where)
		"strike_1","strike_2","strike_3":
			_shot(id,.58,PLATE,2.4)
		"reply_1","reply_2","reply_3":
			_shot(id,.96,DOOR,5.6)
		"turn":
			_shot(id,.46,Vector3(-2.055,.43,2.626),3.35)
		"rise", "sit":
			_shot(id, .42, _chair, 1.7)
		"lamp":
			_shot(id, .48, LAMP, 1.94)
		"cassette":
			_transport = _shot(id, .42, TAPE, 2.1)
		"cassette_stop":
			stop_memory()
			_spooling = 0.
			_transport = _shot(id, .40, TAPE, 2.1)
		"page_down":
			_shot(id, .38)
		"graphite":
			_shot(_take("graphite_", 3, 1), .39)
		"wax":
			# Hold pitch constant. The pencil crosses its first mark at 460 ms.
			_wax = _shot(_take("wax_", 3, 1), .30 if _speaking() else .41, SURVEY, 1.72)
		"bus_pin":
			_shot(id, .35 if _speaking() else .46, SURVEY, 1.72, natural)
		"teletype":
			_shot(id,.39,Vector3(-.474,.978,-.203),3.8)
		"knock":
			_shot(id, 1.03, DOOR, 5.5)
		"lamp_relay":
			_shot(id, 0.43, PATCH, 2.4, natural)
		"lamp_glass":
			_shot(id, 0.41, Vector3(-3.45,1.52,1.1), 4.2)
		"punch":
			_shot(id, 0.52, Vector3(.786,1.46,6.88), 3.2)
		"slip":
			_shot(id, 0.55, Vector3(-.21,.031,7.663), 3.6)
		"snip":
			_shot(id, 0.39, Vector3.INF, 1.0, natural)
		"line_breath":
			_shot("breath", 0.5, BEIGE, 3.6)
		"locked":
			_shot(id, 0.72, DOOR, 2.4)
		"handle":
			# From outside, slowly, and meant to be heard at the desk.
			_shot("locked", 0.9, DOOR, 4.0, 0.86)
		"bolt":
			there.strike(load(there.COMMON % id), DOOR, .62, 4.6)
		"step":
			var ear := _listener()
			var surface := "lino" if ear.z >= 4.0 else "step"
			if _service and _on_runner(ear):
				surface = "runner"
			_shot(_take(surface, 3 if surface == "runner" else 4), 0.28, Vector3.INF, 1.0, natural)
		"clack":
			there.clack()
		"radio_key", "radio_off", "blanket_unfold", "blanket_lay", "cup_down":
			there.strike(load(there.COMMON % id), Vector3.INF, .30)
		"bridge":
			bridge_goes()
		"only_rain", "only_clock", "only_pipe", "only_nothing":
			only(id.trim_prefix("only_").replace("nothing", ""))
		"only_back":
			back()
		"pipe":
			# He is asked and says nothing. Only the pipe behind him knocks.
			there.pipe.once(there.route("radio" if there.away else ("phone" if _receiver != "" else "speaker")))
			sound_caption.emit(there.pipe.PRINT.behind)
		"wet_step":
			_shot(_take(id, 3), 0.58, Vector3(0.3, 0.04, 4.1), 3.0, natural)
		"radio_knob", "radio_preset":
			_shot(id, 0.23 if id == "radio_knob" else 0.34, RADIO_PANEL, 1.5, natural)
		"rewind":
			_transport = _shot(id, .36, TAPE, 1.73)
		"static":
			_tune(contact, natural)
		"clear":
			_shot(id, 0.38, RADIO, 2.1, natural)
		"creak":
			_shot(id, 0.47, Vector3(-0.46, 1.2, 4.32), 2.8, natural)
		"breath":
			_shot(id, 0.55)
		"drip":
			leak_impact.emit()
			_shot(_take("drip", 4), .24, BUCKET, 2.5, 1., "weather")
		"siren", "downspout", "ceiling", "bleed", "bearing":
			_station_detail(id, natural)
		"buzz":
			_shot(id, 0.44, Vector3(-0.4, 2.7, 1.62), 2.1, natural)
		"brass_drop", "brass_pair":
			_shot(id, 0.64 if id == "brass_drop" else 0.49, DRAWER, 6.8 if id == "brass_drop" else 1.85)
		"desk_drawer":
			_shot("drawer", 0.46, DRAWER, 1.43, natural * 1.13)
		"file_drawer", "drawer":
			var closing := _cabinet or id == "drawer"
			_shot("file_shut" if closing else "file_open", 0.52, FILES, 2.24, natural)
		"archive_open", "archive_close":
			_shot("file_shut" if id == "archive_close" else "file_open", 0.43, ARCHIVE, 1.9, natural * 0.92)
		"pickup", "hangup":
			if id == "hangup":
				there.pipe.hangs_up()
			var phone := instrument if instrument != "" else _receiver
			var where := (RED if phone == "red" else BEIGE) if phone != "" else Vector3.INF
			_shot(id, .47, where, 2.05)
		"switch":
			_shot(id, .47, Vector3.INF, 1.0, natural)
		"key", "paper", "click":
			if id != "click" or contact != "dial_key":
				_shot(id, 0.29, Vector3.INF, 1.0, natural)
		"patch_in", "patch_out", "patch_lift", "patch_test":
			_shot(id, 0.31 if id == "patch_lift" else 0.47, PATCH, 1.8, 1.0 if id == "patch_test" else natural)
		"gate", "slider", "latch":
			_shot(id, 0.56 if id == "gate" else 0.39, SELECTOR, 1.86, natural)
		"dial_key":
			_shot(id, .37, BEIGE, 1.4, natural)
		"dial":
			_dialtone.play()
		"beep", "disconnect":
			_shot(id, 0.34)
		_:
			if id.begins_with("dial_"):
				if contact != "dial_key":
					_shot("dial_key", .37, BEIGE, 1.4, natural)
				_shot(id, 0.44)
			elif id.begins_with("echo_") and id.length()==6 and id[-1].is_valid_int():
				_shot("dial_key", .25, BEIGE, 3.5, natural)
				_shot("dial_"+id[-1], 0.34, BEIGE, 3.5)
			else:
				push_warning("Unknown station effect %s" % id)

## Her steps. Away from the station the ground says what it is.
func tread(ground := "", hurried := false) -> void:
	if _stopped:
		return
	if there.away: there.tread(ground, hurried)
	else: fx("step")

## One of her own sounds, from a place where she is not.
func from_desk(take: String, at: Vector3) -> void:
	if not _stopped:
		_shot(take, .44, at, 3.1, _rng.randf_range(0.954, 1.045))

static func _on_runner(ear: Vector3) -> bool:
	var rack_mat := absf(ear.x - 3.652) < 0.479 and absf(ear.z - 6.046) < 1.195
	var gate_mat := absf(ear.x - 2.18) < 0.696 and absf(ear.z - 5.188) < 0.42
	return rack_mat or gate_mat

func _service_mix(ear: Vector3, delta: float) -> void:
	if not _tracks.has("rack"):
		return
	var target := smoothstep(0.7, 1.97, ear.x) * _hall if _service else 0.0
	_inside_service = lerpf(_inside_service, target, 1.0 - exp(-4.6 * delta))
	# The narrow doorway passes some rack noise while in the vestibule.
	var aperture := (_inside_service * 0.77 + _hall * 0.23) if _service else 0.0
	var load_gain := 0.135 + 0.019 * float(_patch_load)
	_mix("rack", aperture * load_gain * (1.0 if _power else 0.38), delta)
	_mix("inverter", aperture * (0.052 if _power else 0.22), delta)
	_mix("threshold", _water * (0.17 + _hall * 0.135) if _service else 0.0, delta)
	_reflections.damping = 0.74 - 0.21 * _inside_service

func _protected(allow_visit := false) -> bool:
	return (_held or _brief_quiet or _occupied or _in_title or _muted or _silence > 0.
		or (_horror >= 4 and not allow_visit) or _receiver != "" or _ring != "" or _speech.playing
		or memory_playing() or _score.ending != "")

func _available(id: String) -> bool:
	match id:
		"bearing": return _power and _fan and _motor > .94
		# In the night that leaves the station the desk radio is dead, and nobody with a
		# siren is left before the exchange.
		"bleed": return _power and _spooling <= 0. and _carrier <= 0. and not there.pipe.on
		"siren": return _horror <= 2 and not there.pipe.on
		"downspout": return _rain > .36 and not there.pipe.on
		"ceiling": return _rain > .36
	return false

## It has been quiet for too long. The next of the rarer noises comes now.
func stir() -> void:
	var next := ""
	for id in ["bleed", "siren", "ceiling"]:
		if _available(id) and (next == "" or _detail_at[id] < _detail_at[next]):
			next = id
	if next != "":
		_detail_at[next] = 0.
		_detail_rest = minf(_detail_rest, 2.5)

func _stop_detail() -> void:
	_returning = false
	if is_instance_valid(_detail) and not _detail.is_queued_for_deletion():
		_detail.stop()
		_detail.queue_free()
	_detail = null

func _station_detail(id: String, pitch: float) -> void:
	_stop_detail()
	match id:
		"siren": _detail = _shot(id, .16, ROAD, 5.7, pitch, "weather")
		"downspout": _detail = _shot(id, .29, GUTTER, 2.5, pitch, "weather")
		"ceiling": _detail = _shot(id, .26, OVERHEAD, 2.45, pitch, "weather")
		"bleed": _detail = _shot(id, .135, RADIO, 1.8, pitch, "weather")
		"bearing": _detail = _shot(id, .24, FAN, 1.64, pitch, "weather")

## The gutter at the desk's own window, although a receiver is up. The wire
## takes in the same recording.
func gutter(gain := 0.) -> AudioStream:
	if gain > 0.:
		_shot("downspout", gain, GUTTER, 2.5, 1., "weather")
	return _field("downspout")

## One ordinary sound after the light on the tile recovers. Only a live
## crossing counts. A busy room, a seek or a reply spends the opportunity. In the
## night that leaves the station the gutter belongs to the man on the radio, and
## nothing sounds here.
func _door_weather(age: float) -> void:
	var previous := _door_age
	_door_age = age
	if _returning and (age < previous or not is_instance_valid(_detail) or not _detail.playing):
		_stop_detail()
	if previous < 0. or previous >= GUTTER_RETURN or age < GUTTER_RETURN or age-previous >= .75:
		return
	if _horror < 5 or _protected(true) or _speaking() or not _available("downspout"):
		return
	if is_instance_valid(_rumble) and _rumble.playing:
		return
	_station_detail("downspout", 1.)
	if is_instance_valid(_detail):
		_returning = true
		sound_caption.emit(DETAIL_TEXT.downspout)

func _ordinary_room(delta: float) -> void:
	# He is still on the line, and only the pipe is heard on it.
	var elsewhere: bool = there.away or there.pipe.listens() < 1.
	if _protected() or _returning or elsewhere:
		if not _returning or _protected(true) or elsewhere:
			_stop_detail()
		# Neither an interruption nor a fast-forward creates a cue on release.
		_detail_rest = maxf(_detail_rest, 4.5)
		return
	var active := is_instance_valid(_detail) and _detail.playing
	# Leave space around an overhead scrape or a passing siren. Keep
	# the splash and the five visible rebounds on the same clock.
	if not active:
		_drip_at -= delta
	_detail_rest = maxf(0., _detail_rest-delta)
	for id in _detail_at:
		if _available(id):
			_detail_at[id] -= delta
	if _detail_rest <= 0. and not active:
		for id in _detail_at:
			if _detail_at[id] > 0. or not _available(id):
				continue
			# The brass bushing only chatters at the turn of the fan.
			if id == "bearing" and absf(sin(_swing)) < .84:
				continue
			var interval: Vector2 = DETAIL_INTERVALS[id]
			_detail_at[id] = _rng.randf_range(interval.x, interval.y)
			_detail_rest = _rng.randf_range(13., 21.)
			_drip_at = maxf(_drip_at, 3.4)
			fx(id)
			if not _introduced.has(id) or id not in ["downspout", "bearing"]:
				sound_caption.emit(DETAIL_TEXT[id])
				_introduced[id] = true
			return
	if not active and _drip_at <= 0. and _rain > .21:
		fx("drip")
		_drip_at = _rng.randf_range(9.1, 27.)

func _process(delta: float) -> void:
	# Let the previous mixer callback finish before replacing this frame's
	# spatial gains, even when an uncapped game is several mix blocks ahead.
	# Never do work or wait for a signal while owning the audio device.
	AudioServer.lock()
	AudioServer.unlock()
	if _speech == _local:
		_visitor()
	if not _recall.is_empty():
		_memory_tick(delta)
	_silence = maxf(0.0, _silence - delta)
	if _live_warning:
		# The knock follows the last word, not the file's nominal length.
		# Keep the room down through that gap on a slow audio device.
		_silence = maxf(_silence, 3.25)
		_live_warning = _speech.playing
	_retune = maxf(0., _retune - delta)
	var silent := _muted or _silence > 0
	var speaking := _speaking()
	# With one ear on an open line the room is only half as far away.
	var target := 0.0 if silent else (0.55 if speaking else minf(there.pipe.listens(), 0.7 if far.place != "" else 1.0))
	var recalling := memory_playing()
	# The lights go out, and for a moment she hears nothing at all.
	_breath = maxf(0., _breath - delta)
	if _breath > 0.:
		target = minf(target, .3)
	var quiet: bool = _brief_quiet or _speech == _local or recalling
	_soften_thunder(delta, quiet or silent, speaking)
	if quiet:
		target = minf(.36, target)
	_presence = lerpf(_presence, .07 if _alone else 1., 1. - exp(-delta/(1.3 if _alone else _recovery)))
	var duration := 0.055 if target < _duck else _recovery
	if absf(_duck - target) > 0.0001:
		_duck = lerpf(_duck, target, 1.0 - exp(-delta/duration))
		_level("weather", _vol_weather * _duck)
	var ear := _listener()
	_hall = lerpf(_hall, smoothstep(3.72, 5.36, ear.z), 1.0 - exp(-5.0 * delta))
	if there._hold <= 0.:
		_home = move_toward(_home, 0. if there.away else 1., delta / .3)
	_service_mix(ear, delta)
	_reflections.wet = there.reverb() if there.away else 0.105 + 0.155 * _hall
	there.frame(delta)
	_mix("title", 0.47 if _in_title else 0.0, delta * (1.0 if _in_title else 0.42))
	_mix("roof", (0.28 - 0.105 * _hall) * _rain, delta)
	_mix("pane", 0.245 * _rain, delta)
	_mix("side", 0.23 * _rain, delta)
	_mix("wind", 0.105 + _rain * 0.19, delta)
	# In the new night whatever hums stops with the clunk and not after it.
	var out_at_once := delta * (7. if there.pipe.on and not _power else 1.)
	_mix("transformer", 0.17 if _power else 0.0, out_at_once)
	_mix("hum", 0.117 if _power and _lights else 0.0, out_at_once)
	if there.pipe.on and not _tracks.has("tubes"):
		_cache.tubes = load(there.COMMON % "tubes")
		_loop("tubes", "tubes", TUBES, .85)
	_mix("tubes", TUBES_GAIN if there.pipe.on and _power and _lights else 0.0, out_at_once)
	# Match the physical desk motor's spin-down time and turning rate.
	_motor = move_toward(_motor, 1.0 if _power and _fan else 0.0, delta * 0.83)
	_swing += _motor * delta * 0.604
	var air := Vector3.BACK.rotated(Vector3.UP, -0.31 + 0.585 * sin(_swing))
	var toward := maxf(0.0, air.dot((ear - FAN).normalized()))
	if _tracks.has("fan"):
		_tracks.fan.pitch_scale = 0.46 + 0.54 * _motor
	var fan_gain := _motor * (0.128 + 0.112 * pow(toward, 4.0))
	_mix("fan", fan_gain * (.07 if _brief_quiet else 1.), delta)
	if not _speech.playing:
		_spooling = maxf(0.0, _spooling - delta)
		_carrier = maxf(0.0, _carrier - delta)
	_mix("reel", 0.21 if _spooling > 0 else 0.0, delta)
	_mix("line", 0.11 if _receiver != "" or _carrier > 0 else 0.0, delta)
	_line_frame(delta)
	# A burst has the ear while it sounds. Between two of them the other end is back.
	_peal = maxf(0., _peal - delta)
	_level("wire", far.frame(delta, speaking, _ring != "" and _peal > 0.))
	_drag_frame(delta)
	_dead_at = _dead_at-delta if _dead and not _speech.playing else DEAD_NEXT
	if _dead_at <= 0.:
		_shot("tick", .27, Vector3.INF, 1., .93, "speech")
		_dead_at += DEAD_BEAT
	_mix("undertow", minf(_horror, 5) * 0.012 if _score.chapter == 0 and not _brief_quiet else 0.0, delta)
	var busy: bool = speaking or _ring != "" or (_receiver != "" and _score.ending == "")
	_score.tick(delta, silent or busy or _brief_quiet or recalling or _open != "" or (_held and _score.ending == ""))
	_ring_interval -= delta
	var bell_level := .36 if speaking else .83
	if _ring != "" and _ring_interval <= 0 and far.alone <= 0.:
		var red := _ring == "red"
		_ringer = _shot("beige_once" if _once else _ring, bell_level, RED if red else BEIGE, 2.75) as AudioStreamPlayer3D
		_ring_interval = INF if _once else (5.65 if red else 6.0)
		_peal = 1.7 if red else 1.4
		if there.away and _ringer:
			# Through the wall, for somebody in the yard.
			_ringer.attenuation_filter_cutoff_hz = 1500.
			_ringer.attenuation_filter_db = -24.
			_ringer.max_db = -15.
		# A prepared crew can leave an already covered prediction on the
		# hook for nine minutes. Keep its first three pairs and the lamp.
		# The next caller gets a fresh attack even on an overlapping line.
		_ring_count += 1
		if _covered and _ring_count>=3:
			_ring_interval = 28.
	if is_instance_valid(_ringer):
		# Hold through a breath on the open line, then let the bell come
		# back over several strikes. An abrupt return sounds like a third gong.
		var response := .024 if speaking else .164
		_ringer.volume_linear = lerpf(_ringer.volume_linear, bell_level, 1.-exp(-delta/response))
		# The hard corridor carries a bell into the service wing. Leave room
		# above the inverter noise without making the desk any louder.
		_ringer.unit_size = 2.75 + 0.98 * _inside_service
	_ordinary_room(delta)
