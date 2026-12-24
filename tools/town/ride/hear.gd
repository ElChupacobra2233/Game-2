extends "../common/hear.gd"
## Two drives of the real place through the real mixer, at their own pace, as common/hear.gd
## does it for a night: the first one to the school, and home with Owen. No picture.
##	godot --headless --path game --audio-driver Dummy -s ../tools/town/ride/hear.gd -- FOLDER
##	python3 tools/town/common/hear.py FOLDER ride
## NAME.json also has every turn of the wipers.

const LOOK := {"way_left":1.2,"way_right":-1.2,"way_on":0.,"way_back":2.7}

class Driver extends Listener:
	var there
	func _town(): return there
	func heard(scene: String) -> void:
		super(scene)
		there.heard(scene)

func _listen() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	seed(7)
	var player = load("res://dispatcher.gd").new()
	root.add_child(player)
	player.cinematic = false; player.walking = true; player.sway = 0.
	var ear = Mixer.new()
	root.add_child(ear)
	ear.levels(.86,.82,1.,1.)
	ear.there._make()
	var night = Night.new()
	var town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player,[] as Array[Node3D],ear.there)
	var she := Driver.new(night,ear,_heard_so_far)
	she.there = town
	town.night = night
	for flag in ["bus_heard","school_called","school_pinned"]: night.flag(flag)
	night.state.list = ""
	town.land("yard>ride")
	she.show()
	await create_timer(2.).timeout
	var nothing := AudioStreamWAV.new()
	nothing.mix_rate = 8000
	var quiet := PackedByteArray(); quiet.resize(8000*900)
	nothing.data = quiet
	_silent.stream = nothing
	root.add_child(_silent)
	var tapes := {"":AudioEffectRecord.new()}
	AudioServer.add_bus_effect(0,tapes[""])
	for id in PARTS:
		tapes["_"+id] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(ear._index(id),tapes["_"+id])
	AudioServer.lock()
	for each in tapes.values(): each.set_recording_active(true)
	_silent.play()
	AudioServer.unlock()
	var last := Time.get_ticks_usec()
	var strokes := 0
	var tops := 0
	var home := false
	var loaded := false
	var after := 0.
	var rest := 0.
	while _heard_so_far()<260.:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := minf(.1,.000001*(now-last))
		last = now
		she.tick(dt)
		town.frame(dt)
		rest = maxf(0.,rest-dt)
		if town.travelling: continue
		if town.where!="ride":
			if home: break
			# Straight back into the truck, with Owen.
			home = true
			night.flag("school_done"); night.board("owen"); ear.aboard = 1
			she.note("does","there:ride")
			town.go("school>ride")
			continue
		if not loaded and _heard_so_far()>30.:
			loaded = true
			town.restore(town.dump().duplicate(true))
			ear.there.pipe._strokes.clear()
			strokes = 0; tops = 0
			she.note("does","load")
			after = _heard_so_far()
		if loaded and after>0. and _heard_so_far()>after+3.:
			after = 0.
			print("beat after a load: %s, strokes %s" % ["ok" if ear.there.pipe._strokes.size()==3 else "MISSING",ear.there.pipe._strokes])
		var place = town.place
		if place.cab.strokes!=strokes: strokes = place.cab.strokes; she.note("wiper","down")
		if place.cab.tops!=tops: tops = place.cab.tops; she.note("wiper","top")
		var said: Array = place.hints()
		player.face(0. if said.is_empty() or place.drive.corner else LOOK.get(said[0],0.),-.04)
		var stands: bool = place.drive.halted!="" and absf(place.drive.speed)<.1
		_press(player.keys.forward,not (stands and place.near=="school" and not home) and not (absf(place.drive.speed)<.05 and fmod(_heard_so_far(),1.)<.15))
		if stands and place.near=="school" and not home and not she.speaking():
			she.note("does","there:school")
			town.use("door")
	_press(player.keys.forward,false)
	she.note("over",town.where)
	for id: String in tapes:
		tapes[id].set_recording_active(false)
		tapes[id].get_recording().save_to_wav(folder.path_join("ride"+id+".wav"))
	FileAccess.open(folder.path_join("ride.json"),FileAccess.WRITE).store_string(JSON.stringify(she.marks))
	print("ride: %.0f s, %d marks, in %s" % [_heard_so_far(),she.marks.size(),town.where])
	tapes.clear()
	_silent.stop()
	she.leave(); she.there = null
	she.talk.hud = null
	she.talk.channel_of = Callable()
	town.clear()
	await ear.drain()
	quit()

func _press(key: Key, down: bool) -> void:
	if Input.is_physical_key_pressed(key)==down: return
	var e := InputEventKey.new()
	e.physical_keycode = key; e.keycode = key; e.pressed = down
	Input.parse_input_event(e)
