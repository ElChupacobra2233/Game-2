extends Node3D
## C–2 is a two-track field dub. A break in desk traffic never loses the counter.
signal marked
signal close_requested
signal feedback_requested(id: String)

const Deck := preload("res://desk/dub/deck.gd")
const Review := preload("res://desk/dub/review.gd")
const LINES := "res://campaign/lines.json"
const VOICE := "res://sound/campaign/vo/%s_0.ogg"
const SLOT := 6.
const END := 17.999
const STOP := 0
const REW := 1
const PLAY := 2
const FF := 3
const TRACK := 4
const MARK := 5
const JOG := 6
var focused := false
var playing := false
var _deck := Deck.new()
var _sheet := Review.new()
var _speaker := AudioStreamPlayer.new()
var _layer := CanvasLayer.new()
var _lines := []
var _clips: Array[AudioStream] = []
var _memo := {}
var _pad := false
var _rewinding := false
var _jogging := false
var _changed_track := false
var _drag := Vector2.ZERO
var _last := .0
var _stick := .0
var _note := ""
var _warning := .0
var _lit := false

func _ready() -> void:
	add_child(_deck)
	_layer.layer = 0
	_layer.visible = false
	add_child(_layer)
	_layer.add_child(_sheet)
	_speaker.name = "CountyDub"
	add_child(_speaker)

func _notification(what: int) -> void:
	# A release that happened over the pause menu never reaches handle().
	if focused and what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_jogging = false
		_stick = .0
		_deck.hover(-1)
		_sheet.hover(-1)

func _load_tracks() -> void:
	if not _lines.is_empty():
		return
	var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	for track in ["line","desk"]:
		for section in 3:
			var id := "c3_dub_%s%d" % [track,section+1]
			_lines.append(scenes[id][0])
			var path := VOICE % id
			# The printed speech remains usable even on a subtitle-only build.
			_clips.append(load(path) if ResourceLoader.exists(path) else null)

func illuminate(lit: bool, stored: Dictionary) -> void:
	_lit = lit
	_deck.illuminate(_lit,stored.get("marked",false))

func enter(camera: Camera3D, memo: Dictionary, pad: bool, prefs: Dictionary) -> void:
	_load_tracks()
	_stop()
	_jogging = false
	_changed_track = false
	_stick = .0
	_warning = .0
	_note = ""
	_memo = memo
	_memo.counter = clampf(float(memo.get("counter",0.)),0.,END)
	_memo.track = clampi(int(memo.get("track",0)),0,1)
	_memo.marked = bool(memo.get("marked",false))
	_memo.read = int(memo.get("read",0))&63
	_speaker.bus = StringName(prefs.get("speech_bus",&"Master"))
	focused = true
	_pad = pad
	_layer.visible = true
	_sheet.begin(int(prefs.get("caption_size",23)),pad)
	_deck.enter(camera,float(prefs.get("sway",1.))<=.01)
	_refresh(1.)

func leave() -> void:
	if not focused:
		return
	_stop()
	_speaker.stream = null
	_jogging = false
	_stick = .0
	_deck.leave()
	_layer.visible = false
	focused = false
	_memo = {}

func _section() -> int:
	return clampi(floori(float(_memo.counter)/SLOT),0,2)

func _address() -> int:
	return int(_memo.track)*3+_section()

func _stop() -> void:
	playing = false
	_rewinding = false
	_speaker.stop()

func _listen() -> void:
	var clip := _clips[_address()]
	var elapsed := float(_memo.counter)-_section()*SLOT
	_speaker.stop()
	if clip!=null and elapsed<clip.get_length():
		_speaker.stream = clip
		_speaker.play(elapsed)

func _start() -> void:
	_rewinding = false
	playing = true
	if _changed_track or float(_memo.counter)>=END:
		_memo.counter = _section()*SLOT
	_changed_track = false
	_listen()

func _select(section: int, listen: bool) -> void:
	_stop()
	_memo.counter = clampi(section,0,2)*SLOT
	if listen:
		_start()
	_clear_note()

func _seek(counter: float) -> void:
	_stop()
	_changed_track = false
	_memo.counter = clampf(counter,0.,END)
	_clear_note()

func _track(track: int) -> void:
	# Keep the exact head position. PLAY on a switched track starts the full phrase.
	_stop()
	_memo.track = track
	_changed_track = true
	_clear_note()

func _clear_note() -> void:
	_note = ""
	_warning = .0

func _mark() -> void:
	_stop()
	if _memo.marked:
		_clear_note()
		return
	_warning = 4.8
	if int(_memo.track)==0:
		_note = "The witness is on LINE. Switch to DESK to mark the reply at this counter."
	elif _section()!=2:
		_note = "That reply has no time on it. Check the caller on LINE and try another counter."
	elif (int(_memo.read)&4)==0:
		_note = "Check LINE at this counter. You need the caller’s request as well as the reply."
	else:
		_clear_note()
		_memo.marked = true
		_deck.illuminate(_lit,true)
		marked.emit()

func _press(key: int) -> void:
	_stick = .0
	_clear_note()
	if key==Review.RETURN:
		close_requested.emit()
		return
	if key>=Review.ROUTE:
		key = TRACK if key-Review.ROUTE!=_memo.track else -1
	if key<0:
		return
	if key>=Review.INDEX:
		feedback_requested.emit("key")
		_select(key-Review.INDEX,true)
		_deck.press(PLAY)
		_refresh(.0)
		return
	_deck.press(key)
	feedback_requested.emit("rewind" if key in [REW,FF] else "key")
	match key:
		STOP: _stop()
		REW:
			_stop()
			_rewinding = true
		PLAY:
			if playing: _stop()
			else: _start()
		FF: _select(_section()+1,playing)
		TRACK: _track(1-int(_memo.track))
		MARK: _mark()
	if focused:
		_refresh(.0)

func _refresh(delta: float) -> void:
	_memo.read = int(_memo.read)|(1<<_address())
	var mode := "REWINDING" if _rewinding else "PLAYING" if playing else "SHUTTLE" if _jogging or _stick!=0. else "STOPPED"
	_sheet.show_record(_memo,_lines[_address()],_section(),mode,_note)
	_deck.pose(delta,_memo.counter,_memo.track,REW if _rewinding else PLAY if playing else -1)

func update(delta: float) -> void:
	if not focused:
		return
	if _warning>.0:
		_warning -= delta
		if _warning<=.0:
			_note = ""
	if _stick!=.0:
		_seek(float(_memo.counter)+delta*_stick*6.8)
	elif _rewinding:
		_memo.counter = maxf(.0,float(_memo.counter)-20.*delta)
		if _memo.counter<=.0:
			_stop()
			feedback_requested.emit("click")
	elif playing:
		var previous := _section()
		_memo.counter = minf(END,float(_memo.counter)+delta)
		if _memo.counter>=END:
			_stop()
			feedback_requested.emit("click")
		elif previous!=_section():
			_listen()
	_refresh(delta)

func _device(pad: bool) -> void:
	if _pad!=pad:
		_pad = pad
		_sheet.controls(_pad)
		_sheet.hover(-1)
		_deck.hover(-1)
	if not _pad:
		_stick = .0
	else:
		_jogging = false

func _cue_move(direction: int) -> void:
	feedback_requested.emit("click")
	_select(_section()+direction,playing)
	_refresh(.0)

func _pick(point: Vector2) -> int:
	var target := _sheet.pick(point)
	return target if target>=0 else _deck.pick(point)

func handle(event: InputEvent) -> bool:
	if not focused:
		return false
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>.1 or not _pad:
			_device(false)
			var over := _pick(event.position)
			_deck.hover(over)
			_sheet.hover(over)
			if _jogging:
				var motion: Vector2 = event.position-_drag
				_seek(_last+(motion.x-motion.y)*.048)
				_refresh(.0)
		return true
	if event is InputEventMouseButton:
		_device(false)
		if not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			_jogging = false
			return true
		if not event.pressed: return true
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var target := _pick(event.position)
				if target==JOG:
					_stop()
					_jogging = true
					_drag = event.position
					_last = _memo.counter
					feedback_requested.emit("click")
				else:
					_press(target)
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				_seek(float(_memo.counter)+(-.5 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .5))
				feedback_requested.emit("click")
				_refresh(.0)
			MOUSE_BUTTON_RIGHT: close_requested.emit()
		return true
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_X:
		if absf(event.axis_value)>.28:
			_device(true)
			_stick = event.axis_value
		else:
			_stick = .0
		return true
	if event is InputEventJoypadButton and event.pressed:
		_device(true)
		match event.button_index:
			JOY_BUTTON_A: _press(PLAY)
			JOY_BUTTON_B: close_requested.emit()
			JOY_BUTTON_X: _press(STOP)
			JOY_BUTTON_Y: _press(TRACK)
			JOY_BUTTON_LEFT_SHOULDER: _press(REW)
			JOY_BUTTON_RIGHT_SHOULDER: _press(MARK)
			JOY_BUTTON_DPAD_LEFT: _cue_move(-1)
			JOY_BUTTON_DPAD_RIGHT: _cue_move(1)
			JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN: _press(TRACK)
			_: return false
		return true
	if event is InputEventKey and event.pressed:
		if event.echo: return true
		_device(false)
		var code: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		match code:
			KEY_SPACE,KEY_E: _press(PLAY)
			KEY_S: _press(STOP)
			KEY_R,KEY_HOME: _press(REW)
			KEY_F: _press(FF)
			KEY_TAB,KEY_UP,KEY_DOWN: _press(TRACK)
			KEY_ENTER,KEY_KP_ENTER: _press(MARK)
			KEY_LEFT: _cue_move(-1)
			KEY_RIGHT: _cue_move(1)
			KEY_1,KEY_2,KEY_3: _press(Review.INDEX+code-KEY_1)
			KEY_ESCAPE: close_requested.emit()
			_: return false
		return true
	return false
