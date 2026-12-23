extends "res://../tools/town/walk.gd"
## The walk with the real mixer and the recorded voices, for tools/town/common/hear.py.
## Godot has to write a film, or sound and time do not belong together:
##
##     godot --path game --disable-render-loop --fixed-fps 60 --resolution 160x90 --write-movie FOLDER/x.avi \
##         -s ../tools/town/exchange/hear.gd -- exchange --script=../tools/town/exchange/night.txt --dir=FOLDER
##
## Leaves night.wav, its parts and night.json in FOLDER.

const Mixer := preload("res://sound/sound.gd")
const Talk := preload("res://dialogue.gd")
const PARTS := ["speech","weather","room"]

var mixer
var tapes := {}

class Told extends "res://../tools/town/walk.gd".Stub:
	var ear
	var talk = Talk.new()
	var at := 0.
	var marks := []
	func open(mixer_) -> void:
		ear = mixer_
		talk.sound = ear
		talk.hud = self
		talk.prefs = {"subtitles":true,"caption_size":21}
		talk.channel_of = func(id: String) -> String: return ear.recorded_for(id)
		talk.made = func(id: String) -> bool:
			var row := _row(id)
			return row.get("cue","")!="" and town.cue(row.cue)
		talk.started.connect(func(id,_who,_words): note_("line",id))
		talk.heard.connect(_over)
	func note_(kind: String, what: String) -> void: marks.append([snappedf(at,.001),kind,what])
	func caption(_who, _words, _size) -> void: pass
	func _row(id: String) -> Dictionary:
		for rows in _scenes.values():
			for row in rows:
				if row.get("id","")==id: return row
		return {}
	func busy() -> bool: return talk.busy()
	func say(scene: String) -> void:
		for row in _scenes.get(scene,[]): talk.enqueue(row.id,row.get("speaker",""),row.get("text",""))
	func takes(scene: String) -> Array: return _scenes.get(scene,[]).map(func(row): return row.id)
	func _over(id: String) -> void:
		note_("end",id)
		var scene := id.trim_prefix("t_").rsplit("_",true,1)[0]
		if takes(scene) and takes(scene)[-1]==id: town.heard(scene)
	func tick(dt: float) -> void:
		at += dt
		talk.tick(dt)
		var inside: bool = town.place!=null and town.place.here().z<-.1
		ear.sync({"place":"exchange","context":state,"rain":.75,"ringing":"","receiver":"","power":true,"lights":true,"fan":false,"time":state.time,"second_hand":at,"echo":.5 if inside else -1.})

func _story() -> RefCounted:
	mixer = Mixer.new()
	root.add_child(mixer)
	mixer.levels(.86,.82,1.,1.)
	mixer.there._make()
	var told := Told.new()
	told.open(mixer)
	return told

func _land(way: String, data: Variant = null) -> void:
	town.sound = mixer.there
	await super(way,data)
	tapes[""] = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,tapes[""])
	for id in PARTS:
		tapes["_"+id] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(mixer._index(id),tapes["_"+id])
	AudioServer.lock()
	for each in tapes.values(): each.set_recording_active(true)
	AudioServer.unlock()
	night.at = 0.

func _end() -> void:
	for id: String in tapes:
		tapes[id].set_recording_active(false)
		tapes[id].get_recording().save_to_wav(out.path_join("night"+id+".wav"))
	FileAccess.open(out.path_join("night.json"),FileAccess.WRITE).store_string(JSON.stringify(night.marks))
	print("HEAR  %.0f s, %d marks" % [night.at,night.marks.size()])
	night.talk.hud = null
	super()
