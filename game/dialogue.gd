extends RefCounted
## Serialized speech queue. A restored shift repeats the interrupted sentence from its start.
signal heard(id:String)
signal started(id:String,speaker:String,words:String)
signal finished
var sound
var speaker_name:=Callable()
# Only in the night that leaves the station: what a line is heard through, and
# whether a place makes the sound of a line in brackets itself.
var channel_of:=Callable()
var made:=Callable()
var hud
var queue:Array = []
var current := {}
var remaining := 0.0
var gap := 0.0
var prefs:Dictionary
var _duration := 0.
var _elapsed := 0.
var _caption_phase := -1
var _start_frame := -1
var _sample := -1.
var _advanced := -1.
const LIVE_LIMIT := .60
const STALL_LIMIT := .34

const WINDOW := "window_warning_0"
const VISITOR := "behind_0"
const OUTSIDE := "self_door_0"
# The same two strikes anchor both source channels. The audible returns
# are timed from the second strike in tools/audio/clues.py::pencil_reply.
const PENCIL := {"c4_ident_kitchen_0":.25, "c4_ident_stockyard_0":1.15}
const REAR_LATCH := ["bus_river_3","cal_aftermath_1"]

func enqueue(id:String,speaker:String,caption:String) -> void:
	# An optional open circuit never holds a dispatch instruction in the queue.
	if id == WINDOW and busy():
		return
	if current.get("id","") == WINDOW or (not queue.is_empty() and queue[0].id == WINDOW):
		clear()
	queue.append({"id":id,"speaker":speaker,"text":caption})

func busy() -> bool:
	return not current.is_empty() or not queue.is_empty()

func tick(dt:float) -> void:
	if current.is_empty():
		gap = maxf(0,gap-dt)
		if queue.is_empty() or gap>0: return
		current = queue.pop_front()
		_start_frame = Engine.get_process_frames()
		if current.speaker=="" and made.is_valid() and made.call(current.id): remaining = sound.length(current.id)
		elif channel_of.is_valid(): remaining = sound.voice(current.id,current.speaker,channel_of.call(current.id),queue.is_empty() or queue[0].speaker!=current.speaker)
		else: remaining = sound.voice(current.id)
		if not current.get("logged",false):
			started.emit(current.id,current.speaker,current.text)
			current.logged = true
		if remaining <= 0: remaining = clampf(current.text.length()/15.0,1.5,8)
		_duration = remaining
		_elapsed = 0.
		_sample = -1.
		_advanced = -1.
		refresh_caption()
	else:
		_elapsed += dt
		remaining = _duration - _elapsed
		# Driver startup or a busy mixer can leave a syllable in the player
		# when the nominal caption ends. Follow a moving audio clock for the
		# latch and line ending, without advancing captions ahead of schedule.
		if Engine.get_process_frames() != _start_frame and (remaining <= 0. or current.id in REAR_LATCH or current.id in PENCIL):
			var playback:float = sound.voice_elapsed()
			var grace := minf(1.8,_duration*.34)
			# A live mixer can still be emitting the final word beyond
			# startup grace. Extend only on measured forward progress,
			# never on the first sample of a stalled or missing device.
			# The rate floor also caps elapsed time at duration / .60.
			if _sample>=0. and playback>_sample:
				_advanced=_elapsed
			_sample=playback
			var moving:=_advanced>=.0 and _elapsed-_advanced<STALL_LIMIT
			if playback>0. and playback>=_elapsed*LIVE_LIMIT and (_elapsed<_duration+grace or moving):
				remaining = maxf(remaining,_duration-playback)
		if remaining<=0: skip()
		elif _caption_phase != _phase():
			refresh_caption()

func _phase() -> int:
	if current.id in PENCIL:
		var at := _duration - remaining
		if at >= .49 + PENCIL[current.id]: return 3
		if at >= .49: return 2
		if at >= .18: return 1
		return 0
	if current.id in REAR_LATCH and remaining <= 1.78:
		return 1
	if current.id == VISITOR:
		var elapsed := _duration - remaining
		# The actor and chair use the same playback clock. Until a mix block
		# has run (including a single-frame skip), retain the scene timeline.
		if Engine.get_process_frames() != _start_frame:
			var playback: float = sound.visitor_elapsed()
			if playback > 0.: elapsed = playback
		if elapsed >= 2.40: return 2
		if elapsed >= 1.61: return 1
	return 0

func refresh_caption() -> void:
	if current.is_empty(): return
	_caption_phase = _phase()
	var who:String = speaker_name.call(current.speaker) if speaker_name.is_valid() else current.speaker
	# Somebody who has lost his name still speaks. Only what nobody says is a sound.
	var spoken:bool = current.speaker!=""
	var body:String = current.text
	if current.id in PENCIL and _caption_phase < 3:
		# These are sound captions even when dialogue captions are off.
		# Leave the measured gap in print once the breath arrives.
		var stage:String = ["Tape running.", "Tap.", "Tap. Tap."][_caption_phase]
		body = body.get_slice(" • ",0) + " • " + stage + "]"
	if current.id in REAR_LATCH and _caption_phase == 1:
		who = ""
		spoken = false
		body = "[Metal scrapes. Two clicks.]"
	if current.id == VISITOR:
		var lines := body.split(". ",false,1)
		if _caption_phase == 1 or (_caption_phase == 2 and not prefs.subtitles):
			who = ""
			spoken = false
			body = "[Chair creaks at the desk.]" if not prefs.subtitles else "[A chair creaks.]"
		elif lines.size()==2:
			who = "Through the door" if _caption_phase==0 else "At the desk"
			body = lines[0]+"." if _caption_phase==0 else lines[1]
	if current.id == OUTSIDE and not prefs.subtitles:
		# Where it comes from matters as much as what it says.
		who = ""
		spoken = false
		body = "[A whisper at the front door.]"
	hud.caption(who,body if prefs.subtitles or not spoken else "",prefs.caption_size)

func skip() -> void:
	if current.is_empty():
		return
	var id:String = current.id
	current = {}
	sound.stop_voice()
	hud.caption("","",21)
	gap = 0.16
	if id=="c6_end_long_book_0" and not queue.is_empty():
		# Give Ruth time to realize the operator hasn't answered.
		gap = 1.85 if queue[0].id=="c6_end_unattended_0" else .65
	elif id=="c6_end_unattended_0":
		gap = 1.10
	heard.emit(id)
	if queue.is_empty(): finished.emit()

## These lines are not said any more. The others stay.
func drop(ids: Array) -> void:
	queue = queue.filter(func(row: Dictionary) -> bool: return row.id not in ids)
	if current.is_empty() or current.id not in ids: return
	current = {}
	sound.stop_voice()
	hud.caption("","",21)
	gap = .16

func clear() -> void:
	current = {}
	remaining = 0
	gap = 0
	queue.clear()
	sound.stop_voice()
	hud.caption("","",21)

func dump() -> Array:
	var data := queue.duplicate(true)
	if not current.is_empty():
		data.push_front(current.duplicate())
	return data
