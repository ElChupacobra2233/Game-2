extends "res://../tools/town/school/whole.gd"
## Walks through the real school at a walk, says and skips nothing, and writes down
## what is heard: OUT/school.wav, its parts and school.json, for common/hear.py.
##	tools/town/school/listen.sh OUT		5 minutes, in real time

const PARTS := ["speech","weather","room"]
var _silent := AudioStreamPlayer.new()
var _tapes := {}
var _marks := []
var _on := false

func heard_so_far() -> float: return _silent.get_playback_position()+AudioServer.get_time_since_last_mix() if _silent.playing else 0.
func mark(kind: String, what: String): _marks.append([snappedf(heard_so_far(),.001),kind,what])

func quiet(most := 60.):
	if not _on:
		await super(most)
		return
	var since := Time.get_ticks_msec()
	while g.dialogue.busy() or night.jumping() or g.town.travelling:
		await process_frame
		if Time.get_ticks_msec()-since>most*1000.: return fail("somebody speaks for %.0f s" % most)

func go(x: float, z: float):
	var press := func(down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = down
		Input.parse_input_event(e)
	var goal := Vector2(x,z)
	var since := Time.get_ticks_msec()
	mark("does","go %.1f,%.1f" % [x,z])
	press.call(true)
	while true:
		var p: Vector3 = g.player.global_position-g.town.place.position
		var way := goal-Vector2(p.x,p.z)
		if way.length()<.25: break
		g.player.face(atan2(-way.x,-way.y),0.)
		await process_frame
		if not g.town.place or g.town.travelling: break
		if Time.get_ticks_msec()-since>30000:
			fail("did not come to %.1f,%.1f, stands at %.1f,%.1f, modal '%s' cinematic %s walking %s receiver '%s'" % [x,z,p.x,p.z,g.modal,g.player.cinematic,g.player.walking,g.items.receiver]); break
	press.call(false)

func does(id: String):
	mark("does",id)
	await use(id)

func town():
	if g.town.where!="school" or night.has("school_done"):
		await super()
		return
	g.player.position = g.town.place.position+Vector3(9.,.005,20.)
	record()
	for p in [Vector2(18.,8.),Vector2(18.,0.),Vector2(15.,0.),Vector2(15.25,-1.9)]: await go(p.x,p.y)
	await secs(2.); await does("switch"); await secs(2.)
	for p in [Vector2(15.2,-.4),Vector2(13.6,0.),Vector2(8.6,0.)]: await go(p.x,p.y)
	await quiet()
	for p in [Vector2(4.75,0.),Vector2(-11.8,0.),Vector2(-11.8,8.4),Vector2(-14.,11.7)]: await go(p.x,p.y)
	await does("door_3"); await secs(.5); await quiet(); await secs(1.5)
	mark("does","say"); await key(KEY_1); await secs(.5); await quiet()
	for p in [Vector2(-14.,9.),Vector2(-10.2,8.9),Vector2(-9.7,10.2)]: await go(p.x,p.y)
	await does("card"); await secs(1.)
	for p in [Vector2(-9.4,8.9),Vector2(-13.6,8.9),Vector2(-14.,11.7)]: await go(p.x,p.y)
	await does("door_3"); await secs(.5); await quiet(); await secs(2.5)
	await does("owen"); await secs(2.6)
	for p in [Vector2(-13.6,9.),Vector2(-11.8,8.4),Vector2(-11.8,0.),Vector2(9.,0.),Vector2(14.,0.),Vector2(18.,0.),Vector2(18.,8.),Vector2(12.,19.)]: await go(p.x,p.y)
	await secs(1.)
	store()
	print("LISTENED %.0f s, %d failures" % [heard_so_far(),fails])
	quit()

func record():
	var nothing := AudioStreamWAV.new()
	nothing.mix_rate = 8000
	var data := PackedByteArray(); data.resize(8000*900)
	nothing.data = data
	_silent.stream = nothing
	root.add_child(_silent)
	_tapes[""] = AudioEffectRecord.new(); AudioServer.add_bus_effect(0,_tapes[""])
	for id in PARTS:
		_tapes["_"+id] = AudioEffectRecord.new(); AudioServer.add_bus_effect(g.sound._index(id),_tapes["_"+id])
	AudioServer.lock()
	for each in _tapes.values(): each.set_recording_active(true)
	_silent.play()
	AudioServer.unlock()
	_on = true
	g.dialogue.started.connect(func(id,_who,_words): mark("line",id))
	g.dialogue.heard.connect(func(id): mark("end",id))

func store():
	var out := OS.get_environment("OUT")
	for id: String in _tapes:
		_tapes[id].set_recording_active(false)
		_tapes[id].get_recording().save_to_wav(out.path_join("school"+id+".wav"))
	FileAccess.open(out.path_join("school.json"),FileAccess.WRITE).store_string(JSON.stringify(_marks))

