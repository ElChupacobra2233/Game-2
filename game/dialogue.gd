extends RefCounted
## Serialized speech queue. A restored shift repeats the interrupted sentence from its start.
signal heard(id:String)
signal started(id:String,speaker:String,words:String)
signal finished
var sound
var hud
var queue:Array = []
var current := {}
var remaining := 0.0
var gap := 0.0
var prefs:Dictionary

func enqueue(id:String,speaker:String,caption:String) -> void:
	queue.append({"id":id,"speaker":speaker,"text":caption})

func busy() -> bool:
	return not current.is_empty() or not queue.is_empty()

func tick(dt:float) -> void:
	if current.is_empty():
		gap = maxf(0,gap-dt)
		if queue.is_empty() or gap>0: return
		current = queue.pop_front()
		remaining = sound.voice(current.id)
		if not current.get("logged",false):
			started.emit(current.id,current.speaker,current.text)
			current.logged = true
		if remaining <= 0: remaining = clampf(current.text.length()/15.0,1.5,8)
		if prefs.subtitles or current.speaker.is_empty():
			hud.caption(current.speaker,current.text,prefs.caption_size)
	else:
		remaining -= dt
		if remaining<=0: skip()

func skip() -> void:
	if current.is_empty():
		return
	var id:String = current.id
	current = {}
	sound.stop_voice()
	hud.caption("","",21)
	gap = 0.16
	heard.emit(id)
	if queue.is_empty(): finished.emit()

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
