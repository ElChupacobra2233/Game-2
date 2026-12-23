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
const SPEED := .047625 # Metres per second at 1 7/8 ips.
const GAP := .16 # The room tone separating performances in Dialogue.skip().
const SUPPLY := .02434
const TAKEUP := .01534
const THICKNESS := .000018
const LEADER := .0048

var window := ShaderMaterial.new()
var lid := ShaderMaterial.new()
var _keys: Array[MeshInstance3D] = []
var _travel := PackedFloat32Array([0.,0.,0.])
var _reels: Array[MeshInstance3D] = []
var _motion: Array[ShaderMaterial] = []
var _angles := PackedFloat64Array([.0,.0])
var _marks := PackedFloat64Array([.0])
var _lengths := PackedFloat64Array()
var _runtime := .0
var _held := .0
var _rewind := .0
var _restore := .0
var _slack := .0
var _pickup := .0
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
	lid.shader = preload("res://desk/kit_door.gdshader")
	lid.set_shader_parameter("touch",preload("res://desk/touch.png"))
	# The seven performances vary in length. The capstan runs at one speed
	# through the sentences and through the recorded spaces between them.
	for i in SECTIONS:
		_lengths.append(_length(i))
		_runtime += _lengths[i] + (GAP if i+1<SECTIONS else .0)
		_marks.append(_runtime)

func mark(index: int) -> float:
	return _marks[clampi(index,0,SECTIONS)]/_runtime

func bind(body: Node3D, reels: Array[MeshInstance3D]) -> void:
	_reels = reels
	for i in 2:
		var hub := ShaderMaterial.new()
		hub.shader = preload("res://desk/kit_hub.gdshader")
		hub.set_shader_parameter("shaft",SHAFT.normalized())
		hub.set_shader_parameter("across",HINGE.normalized())
		hub.set_shader_parameter("witness",.37 if i==0 else 1.)
		hub.set_shader_parameter("wear",preload("res://desk/bakelite.png"))
		_motion.append(hub)
	for key in ["KitPlay","KitBack","KitStop"]:
		_keys.append(body.get_node(key))
	_spools()

func reset() -> void:
	# New shifts and in-place loads can select the same cue as the old tape.
	_running = false
	_held = .0
	_rewind = .0
	_restore = .0
	_slack = .0
	_pickup = .0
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
		_position = mark(line)
		_slack = .0
		_velocity = .0
		_spools()
	# A short silent gap between two performances keeps the drive engaged.
	if line>=0 and line!=_line:
		if _line<0 and line>0:
			_position = mark(line)
			_spools()
		_line = line
		_duration = _lengths[line]
		_elapsed = .0
		_target = mark(_line)

func rewind() -> void:
	if not _running:
		return
	_restore = _position
	_pickup = _slack
	_rewind = REVERSE
	_held = .0
	_stop = .0
	_elapsed = .0
	_line = 0
	_duration = _lengths[_line]
	_target = .0

func _caps(delta: float) -> void:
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
	# A slow frame must still show the stop stroke before the key returns.
	_stop = maxf(.0,_stop-delta)
	_held = maxf(.0,_held-delta)

func advance(delta: float) -> void:
	if not _running and _stop<=.0 and _velocity==.0 and _slack==.0 and _travel[STOP]<=.0 and _travel[PLAY]<=.0 and _travel[BACK]<=.0:
		return
	_caps(delta)
	if _running and _rewind<=.0:
		_elapsed += delta
		if _line>=0:
			_target = minf(mark(_line+1),mark(_line)+_elapsed/_runtime)
		else:
			_target = minf(1.,_target+delta/_runtime)
	var previous := _position
	if _rewind>.0:
		_rewind = maxf(.0,_rewind-delta)
		var t := 1.-_rewind/REVERSE
		var ease := smoothstep(.0,1.,t)
		_position = lerpf(_restore,.0,ease)
		# Take up the loose leader even on a very short replay. Preserve
		# its displacement if another rewind interrupts this one.
		var phase := sin(t*PI)
		_slack = lerpf(_pickup*(1.-ease),LEADER,phase*phase)
		if _rewind==.0:
			_held = .088
			_slack = .0
			_velocity = .0
	elif _running:
		_position = move_toward(_position,_target,delta*.166)
	else:
		# Release the leader through the spring instead of jumping the hubs
		# to their final angle when a caller cuts in during rewind.
		_slack = move_toward(_slack,.0,delta*SPEED)
		_velocity = move_toward(_velocity,.0,delta*2.48)
		_position = clampf(_position+maxf(.0,_velocity)*delta,.0,1.)
	if _running and delta>.0:
		_velocity = clampf((_position-previous)/delta,.0,.166)
	_spools()

func _wind(index: int, angle: float) -> void:
	_reels[index].basis = Basis(SHAFT.normalized(),angle)
	# Only fast winding can turn farther than a tooth between frames.
	# Use the actual travel, before the angle wraps at one revolution.
	var arc := absf(angle-_angles[index])
	_angles[index] = angle
	var material: ShaderMaterial = null
	if _rewind>.0 and arc>.17:
		material = _motion[index]
		material.set_shader_parameter("arc",arc)
	if _reels[index].material_override != material:
		_reels[index].material_override = material

func _spools() -> void:
	# Each metre transfers its cross section between the two packs. The
	# smaller pack turns faster. Integrate distance over changing radius
	# without subtracting nearly identical radii at the start of a cue.
	var travel := _runtime*SPEED*_position-_slack
	var transfer := travel*THICKNESS/PI
	var left := sqrt(SUPPLY*SUPPLY-transfer)
	var right := sqrt(TAKEUP*TAKEUP+transfer)
	_wind(0,2.*travel/(SUPPLY+left))
	_wind(1,2.*travel/(TAKEUP+right))
	window.set_shader_parameter("radii",Vector2(left,right))
	window.set_shader_parameter("moving",_running and not _safe)
