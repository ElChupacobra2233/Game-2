extends RefCounted
## Kit's handover transport. It follows the host's real playback and never
## schedules audio, changes the selection or emits a second input on restore.
const SHAFT := Vector3(-.03503,.96160,.27219)
const HINGE := Vector3(.99182,.0,.12765)
const PLAY := 0
const BACK := 1
const STOP := 2
const RUNUP := .035
const BRAKE := .078
const REVERSE := .463
const SECTIONS := 7
const RUN := 1.565 # Metres passing the head at 1 7/8 inches per second.
const CORE := .0118
const FULL := .0169

var window := ShaderMaterial.new()
var _keys: Array[MeshInstance3D] = []
var _travel := PackedFloat32Array([0.,0.,0.])
var _reels: Array[MeshInstance3D] = []
var _held := .0
var _rewind := .0
var _restore := .0
var _stop := .0
var _line := -1
var _elapsed := .0
var _duration := 1.
var _target := .0
var _velocity := .0
var _position := .0
var _running := false
var _safe := false

func _init() -> void:
	window.shader = preload("res://desk/kit_window.gdshader")

func bind(body: Node3D, reels: Array[MeshInstance3D]) -> void:
	_reels = reels
	for key in ["KitPlay","KitBack","KitStop"]:
		_keys.append(body.get_node(key))
	_spools()

func reset() -> void:
	# New shifts and in-place loads can select the same cue as the old tape.
	_running = false
	_held = .0
	_rewind = .0
	_restore = .0
	_stop = .0
	_line = -1
	_elapsed = .0
	_target = .0
	_velocity = .0
	_position = .0
	for i in _keys.size():
		_travel[i] = .0
		_keys[i].basis = Basis.IDENTITY
	_spools()

func _cue(id: String) -> int:
	if not id.begins_with("handover_"):
		return -1
	var index := id.trim_prefix("handover_")
	if not index.is_valid_int() or index.to_int() not in range(SECTIONS):
		return -1
	return index.to_int()

func _length(index: int) -> float:
	# A replacement performance or a restored line drives the same tape.
	var path := "res://sound/vo/handover_%d.ogg" % index
	if ResourceLoader.exists(path):
		var clip: AudioStream = load(path)
		if clip:
			return clampf(clip.get_length(),.25,60.)
	return 4.72

func sync(playing: bool, cue: String, reduced: bool) -> void:
	_safe = reduced
	if not playing:
		if _running:
			_stop = .119
		_running = false
		_held = .0
		_rewind = .0
		_line = -1
		return
	var line := _cue(cue)
	if not _running:
		_running = true
		_held = .09
		_stop = .0
		_elapsed = .0
		_line = -1
		_target = .0
		_position = float(maxi(0,line))/SECTIONS
		_velocity = .0
		_spools()
	# A short silent gap between two performances keeps the drive engaged.
	if line>=0 and line!=_line:
		if _line<0 and line>0:
			_position = float(line)/SECTIONS
			_spools()
		_line = line
		_duration = _length(line)
		_elapsed = .0
		_target = float(_line)/SECTIONS

func rewind() -> void:
	if not _running:
		return
	_restore = _position
	_rewind = REVERSE
	_held = .0
	_stop = .0
	_elapsed = .0
	_line = 0
	_duration = _length(_line)
	_target = .0

func _caps(delta: float) -> void:
	_stop = maxf(.0,_stop-delta)
	_held = maxf(.0,_held-delta)
	for i in 3:
		var amount := .0
		if i==PLAY and _running and _rewind<=.0:
			amount = 1. if _held>.0 else .72
		elif i==BACK and _rewind>.0:
			amount = .92
		elif i==STOP and _stop>.0:
			amount = 1.
		var old := _travel[i]
		if is_equal_approx(old,amount):
			continue
		_travel[i] = move_toward(old,amount,delta/(RUNUP if amount>old else BRAKE))
		_keys[i].basis = Basis(HINGE.normalized(),.141*_travel[i])

func advance(delta: float) -> void:
	if not _running and _stop<=.0 and _velocity==.0 and _travel[STOP]<=.0 and _travel[PLAY]<=.0 and _travel[BACK]<=.0:
		return
	_caps(delta)
	if _running:
		_elapsed += delta
		if _line>=0:
			_target = (_line+minf(1.,_elapsed/_duration))/SECTIONS
		else:
			_target = minf(1.,_target+delta/33.)
	var previous := _position
	if _rewind>.0:
		_rewind = maxf(.0,_rewind-delta)
		var t := 1.-_rewind/REVERSE
		_position = lerpf(_restore,.0,smoothstep(.0,1.,t))
		if _rewind==.0:
			_held = .088
			_velocity = .0
	elif _running:
		_position = move_toward(_position,_target,delta*.166)
	else:
		_velocity = move_toward(_velocity,.0,delta*2.48)
		_position = clampf(_position+maxf(.0,_velocity)*delta,.0,1.)
	if _running and delta>.0:
		_velocity = clampf((_position-previous)/delta,.0,.166)
	_spools()

func _spools() -> void:
	# The full pack turns more slowly. Conserving cross-section across the
	# two hubs gives a continuous witness mark through stop and reversal.
	var difference := FULL*FULL-CORE*CORE
	var left := sqrt(FULL*FULL-difference*_position)
	var right := sqrt(CORE*CORE+difference*_position)
	var turn := 2.*RUN/difference
	var tension := .0
	if _rewind>.0:
		# A very short replay can include only a fraction of a revolution.
		# The capstan still takes up the slack in the leader.
		tension = -.34*sin((1.-_rewind/REVERSE)*PI)
	_reels[0].basis = Basis(SHAFT.normalized(),turn*(FULL-left)+tension)
	_reels[1].basis = Basis(SHAFT.normalized(),turn*(right-CORE)+tension)
	window.set_shader_parameter("progress",_position)
	window.set_shader_parameter("moving",_running and not _safe)
