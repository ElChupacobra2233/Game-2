extends "res://../tools/town/test_story.gd"
## Somebody sits through a part of the night at her own pace, and what she hears is
## written down. Story, lines, voices and mixer are those of the game, only the
## rooms are missing: a place is its echo, its rain and the steps she takes there.
##
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/hear.gd -- FOLDER intro
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/hear.gd -- FOLDER school
##
## Takes as long as the scene does. NAME.wav is what comes out, NAME_speech.wav and so
## on are its parts, NAME.json tells who did what when. hear.py listens to them.

const Night := preload("res://town/night.gd")
const Mixer := preload("res://sound/sound.gd")
const Talk := preload("res://dialogue.gd")
const LIFT := 1./preload("res://desk/desk.gd").REACH_SPEED+.35
const PARTS := ["speech","weather","room"]
const CHAIR := Vector3(0,1.3,1.08)

class Listener extends Desk:
	var ear
	var talk = Talk.new()
	var clock: Callable
	var marks := []
	var rest := 0.		# Until her hands are free again.
	var steps := []
	var inside := false

	func _init(story, mixer, clock_: Callable) -> void:
		ear = mixer
		clock = clock_
		talk.sound = ear
		talk.hud = self
		talk.prefs = {"subtitles":true,"caption_size":21}
		talk.channel_of = channel
		talk.started.connect(func(id,_who,_words): note("line",id))
		talk.heard.connect(func(id):
			note("end",id)
			night.finish_take(id))
		ear.there.pipe.struck.connect(func(which,_at): note("pipe",which))
		super(story)
	func note(kind: String, what: String) -> void: marks.append([snappedf(clock.call(),.001),kind,what])
	func caption(_who, _words, _size) -> void: pass
	func speaking() -> bool: return talk.busy()
	func skip() -> void: talk.skip()
	func _line(id: String, speaker: String, text: String) -> void: talk.enqueue(id,speaker,text)
	func _hush(scenes: Array) -> void:
		var gone := []
		for scene in scenes: gone += night.takes(scene)
		talk.drop(gone)
	func _dropped() -> void:
		ear.fx("hangup")
		super()
	func _effect(id: String) -> void:
		note("effect",id)
		if id=="bridge": ear.bridge_goes(9.)
		else: ear.fx(id)
	## As host.gd has it.
	func channel(id: String) -> String:
		var out: String = night.channel_of(id)
		if night.state.place: return "radio" if out=="speaker" else out
		if out=="": return "red" if receiver=="red" else "phone"
		if out in ["phone","speaker"]: return "speaker" if night.hands_free and receiver!="beige" else "phone"
		return out
	func show() -> void:
		var state := {"place":night.state.place,"context":night.state,"rain":night.rain,"ringing":night.ringing if receiver!=night.ringing else "","receiver":receiver,
			"power":true,"lights":true,"fan":true,"time":night.time,"second_hand":night.second_hand()}
		if night.state.place:
			state.grounds = night.state.place in ["yard","poles"]
			state.echo = .12 if night.state.place=="ride" else (.5 if inside else -1.)
		ear.sync(state)
	func tick(dt: float) -> void:
		night.tick(dt)
		talk.tick(dt)
		show()
		rest = maxf(0.,rest-dt)
		if steps:
			steps[0] -= dt
			if steps[0]<=0.:
				steps.pop_front()
				ear.tread("tile" if inside else "asphalt" if night.state.place else "lino",false)
	func walk(count: int) -> void:
		for i in count: steps.append(randf_range(.50,.57))
		rest = count*.55+.3
	func do(what: String) -> void:
		note("does",what)
		match what.get_slice(":",0):
			"red","beige":
				ear.fx("pickup",what)
				super(what)
				if talk.busy(): talk.gap = LIFT
			"hangup":
				ear.fx("hangup")
				super(what)
			"there","home":
				var from: String = night.state.place if night.state.place else "station"
				var to := what.get_slice(":",1) if ":" in what else "station"
				if from==to: return
				if receiver: do("hangup")
				ear.aboard = night.state.aboard.size()
				var dark: float = ear.travel(from+">"+to)
				ear.there.hush()
				inside = false
				super(what)
				if to=="school":
					ear.there.mouth("loudspeaker",CHAIR+Vector3(0,1.3,-7.))
					ear.there.mouth("door",CHAIR+Vector3(0,.1,-1.3))
				show()
				rest = dark+1.
			"walk": walk(int(what.get_slice(":",1)))
			"in": inside = true
			"scene": night.say(what.get_slice(":",1))
			"clack": night.clack(int(what.get_slice(":",1)))
			"job": super(what)
			"dial":
				for i in 4: ear.there.later(.1+.34*i,func() -> void: ear.fx("dial_key"))
				rest = 1.6
				super(what)
			_: super(what)
		show()

var _silent := AudioStreamPlayer.new()

func _initialize() -> void: _listen.call_deferred()

func _heard_so_far() -> float: return _silent.get_playback_position()+AudioServer.get_time_since_last_mix() if _silent.playing else 0.

## What the stand-in of a place asks for, as things she does.
func _errands(place: String) -> Array:
	var out := []
	var room: Node = load("res://town/%s/place.gd" % place).new()
	for task in room.tasks():
		if task.get("there","")!="": out.append("scene:"+task.there)
		for step in task.steps:
			out += ["walk:7","in"]
			if step.get("say","")!="": out.append("scene:"+step.say)
			if step.get("clack",1)>0: out.append("clack:%d" % step.get("clack",1))
	room.free()
	return out

func _listen() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var scene := OS.get_cmdline_user_args()[1]
	var most := float(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size()>2 else 420.
	seed(hash(scene))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = CHAIR
	camera.current = true
	var ear = Mixer.new()
	root.add_child(ear)
	ear.levels(.86,.82,1.,1.)	# As the game is delivered.
	ear.there._make()
	var night = Night.new()
	var data := {}
	if scene!="intro":
		# Up to there in a hurry and without a sound.
		var before := Desk.new(Night.new())
		before.night.act("begin")
		var plan := []
		for i in 60000:
			before.tick(STEP)
			if before.night.state.list==scene: break
			if before.speaking() or before.night.busy() or before.night.jumping(): continue
			if plan.is_empty(): plan = _real_plan(before,{},1.)
			if plan: before.do(plan.pop_front())
		print("%s begins at list %s" % [scene,before.night.state.list])
		data = bytes_to_var(before.save())
		before.leave()
	var she := Listener.new(night,ear,_heard_so_far)
	if data: night.restore(data.shift)
	she.show()
	await create_timer(2.).timeout
	var nothing := AudioStreamWAV.new()
	nothing.mix_rate = 8000
	var quiet := PackedByteArray()
	quiet.resize(8000*900)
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
	night.act("begin")
	var first: String = night.state.list
	var plan := []
	var idle := 0.
	var pace := 1.6
	var last := Time.get_ticks_usec()
	var over := INF
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := minf(.1,.000001*(now-last))
		last = now
		she.tick(dt)
		over -= dt
		if over<=0. or _heard_so_far()>most or night.ending!="": break
		if is_inf(over) and (night.state.list=="house" or first=="handover" and night.state.list!=first):
			over = 4.
		if she.speaking() or night.busy() or night.jumping() or she.rest>0.:
			idle = 0.
			continue
		idle += dt
		if idle<pace: continue
		if plan.is_empty():
			plan = _real_plan(she,{},idle)
			for i in range(plan.size()-1,-1,-1):
				if plan[i].begins_with("job:"): plan = plan.slice(0,i)+_errands(plan[i].get_slice(":",1))+plan.slice(i)
		if plan:
			she.do(plan.pop_front())
			idle = 0.
			pace = randf_range(1.1,2.8)
		elif idle>40.:
			she.note("stuck",night._spot())
			break
	she.note("over",night._spot())
	for id: String in tapes:
		tapes[id].set_recording_active(false)
		tapes[id].get_recording().save_to_wav(folder.path_join(scene+id+".wav"))
	FileAccess.open(folder.path_join(scene+".json"),FileAccess.WRITE).store_string(JSON.stringify(she.marks))
	print("%s: %.0f s, %d marks, until %s" % [scene,_heard_so_far(),she.marks.size(),night._spot()])
	tapes.clear()
	_silent.stop()
	she.leave()
	she.talk.hud = null
	she.talk.channel_of = Callable()
	await ear.drain()
	quit()
