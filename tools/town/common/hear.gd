extends "res://../tools/town/test_story.gd"
## Somebody plays a part of the night at her own pace, and what she hears is written
## down. Story, lines, voices, mixer, thunder and steps are those of the game. She walks
## where the game wants her to: from the chair to the hook, down the hall, across the lot
## to the booth. Only the rooms are missing. A place that is not built yet is its echo,
## its rain and its telephone.
##
##     bash tools/town/common/hear.sh FOLDER intro
##     godot --headless --path game --audio-driver Dummy -s ../tools/town/common/hear.gd -- FOLDER school
##
## The first counts frames instead of seconds (movie mode), so that nothing stutters on a
## busy machine, and takes half as long as the scene. The second takes as long as it does.
## NAME.wav is what comes out, NAME_speech.wav and so on are its parts. hear.py listens to
## them. NAME.json has a row [seconds, kind, what] for everything that happens:
##   line, end       a line of lines.json begins, and is over
##   goal, answers   what stands on her screen from now on, "" when it goes away
##   rings, booth    which telephone on the desk rings from now on, and the one in the yard,
##                   "" when it is over
##   peal            the one in the yard begins to ring once more
##   mains           "off" and "on" again
##   opens           his line is open, and nobody says a word
##   does, goes      what she does, and where she walks (SPOTS)
##   black           so many seconds without a picture, on the way to another place
##   reads           a sound in print, for those who cannot hear it
##   pipe, thunder, effect, stuck, over

const Night := preload("res://town/night.gd")
const Mixer := preload("res://sound/sound.gd")
const Talk := preload("res://dialogue.gd")
const LIFT := 1./preload("res://desk/desk.gd").REACH_SPEED+.35
const PARTS := ["speech","weather","room"]
const CHAIR := Vector3(0,1.3,1.08)
const Body := preload("res://dispatcher.gd")
const Lightning := preload("res://storm/atmosphere.gd")
const PACE := .75	# One step, as in dispatcher.gd.

## Where she stands in the station and in the lot round it, and what she looks at.
const SPOTS := {
	"chair":[Vector3(0,0,1.08),Vector3(0,1.2,-1.6)], "map":[Vector3(0,0,1.08),Vector3(2.4,1.5,.9)],
	"hook":[Vector3(-.3,0,4.4),Vector3(-.89,1.45,4.45)], "south":[Vector3(0,0,7.35),Vector3(0,1.5,8.2)],
	"landing":[Vector3(0,0,8.8),Vector3(0,1.5,8.)], "booth":[Vector3(-8.1,0,1.95),Vector3(-8.1,1.45,1.1)],
	"window":[Vector3(-8.1,0,1.95),Vector3(-3.7,1.5,.3)], "clip":[Vector3(1.05,0,9.1),Vector3(1.2,1.4,8.3)]}
const CORNER := Vector3(-2.6,0,9.4)	# Round the end of the hall.
const SAYS := ["way"]	# Of these answers she takes this one, else the first.
## After these words it is over. The introduction goes on until she knows where the truck is.
const LAST := {"intro":"owen_drive","first":"owen_drive"}
const FROM_THE_FIRST_RING := ["intro","first"]	# The second is the version that ends at the south door.
const RINGS := 4.4	# Nobody lifts a receiver before it has rung.
const WHERE := {"use:flashlight":"hook","did:torch":"hook","use:handset":"hook","help":"hook","there:yard":"south",
	"look:map":"map","use:map":"map","pin":"map","place:box_lift":"booth","place:window_seen":"window","place:truck_key":"booth",
	"place:pipe":"clip","home":"landing"}

class Listener extends Desk:
	var ear
	var talk = Talk.new()
	var clock: Callable
	var marks := []
	var rest := 0.		# Until her hands are free again.
	var steps := []
	var inside := false
	var eyes: Camera3D
	var feet: Vector3 = SPOTS.chair[0]
	var stands := "chair"
	var looks: Vector3 = SPOTS.chair[1]
	var path := []
	var height := CHAIR.y
	var walked := 0.
	var flash := 17.5	# As the storm has it.
	var flashes := 0
	var rumble := INF
	var last := ""
	var over := false
	var early := true	# The tape does not run yet, and nothing may ring before it does.
	var rang := 0.		# So long the telephone on the desk has been ringing.
	var _goal := ""
	var _answers := ""
	var _rings := ""
	var _booth := ""
	var _mains := true
	var _open := false
	var _peal := 0.
	var _dials := 0.
	var _dialled := ""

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
			over = over or last!="" and id==night.takes(last).back()
			night.finish_take(id))
		ear.there.pipe.struck.connect(func(which,_at): note("pipe",which))
		ear.sound_caption.connect(func(text): note("reads",text))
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
		var state := {"place":night.state.place,"context":night.state,"rain":night.rain,"ringing":night.ringing if receiver!=night.ringing and not early else "","receiver":receiver,
			"power":night.power,"lights":night.power,"fan":true,"time":night.time,"second_hand":night.second_hand()}
		if night.state.place:
			state.grounds = night.state.place in ["yard","poles"]
			state.echo = .12 if night.state.place=="ride" else (.5 if inside else -1.)
		ear.sync(state)
	func tick(dt: float) -> void:
		if _dialled!="":
			_dials -= dt
			if _dials<=0.:
				var number := _dialled
				_dialled = ""
				super.do(number)
		night.tick(dt)
		talk.tick(dt)
		show()
		rest = maxf(0.,rest-dt)
		rang += dt
		_reads()
		_move(dt)
		_storm(dt)
		if steps:
			steps[0] -= dt
			if steps[0]<=0.:
				steps.pop_front()
				ear.tread("tile" if inside else "asphalt" if night.state.place else "lino",false)
	## At home and in the lot she really goes there. True as long as she is not there yet.
	func goes(what: String) -> bool:
		if night.state.place not in ["","yard"]: return false
		var to: String = WHERE.get(what,WHERE.get(what.get_slice(":",0),"chair" if night.state.place=="" else stands))
		if to==stands: return false
		var from: Vector3 = SPOTS[stands][0]
		if SPOTS[to][0]!=from:
			if from==SPOTS.chair[0]:
				ear.fx("rise")
				rest = .7
			path = [SPOTS[to][0]] if minf(from.x,SPOTS[to][0].x)>-2. else [CORNER,SPOTS[to][0]]
		note("goes",to)
		stands = to
		looks = SPOTS[to][1]
		rest = maxf(rest,.45)
		return true
	func arrive(at: String) -> void:
		stands = at
		feet = SPOTS[at][0]
		path.clear()
		looks = feet+Vector3(0,1.5,3. if at=="landing" else -3.)
		_look(1.)
	func _move(dt: float) -> void:
		if not eyes or night.state.place not in ["","yard"]: return
		var sits := stands in ["chair","map"] and path.is_empty()
		height = lerpf(height,CHAIR.y if sits else Body.EYE,1.-exp(-dt*6.))
		if path and rest<=.35:
			var before := floori(walked/PACE)
			var gone := minf(feet.distance_to(path[0]),Body.SPEED*dt)
			feet = feet.move_toward(path[0],gone)
			walked += gone
			if floori(walked/PACE)>before: ear.tread("lino" if night.state.place=="" else "concrete" if feet.z>8.2 and absf(feet.x)<1.3 else "asphalt",false)
			if feet.is_equal_approx(path[0]): path.pop_front()
			if path.is_empty() and stands in ["chair","map"]: ear.fx("sit")
		if path: rest = maxf(rest,.35)
		_look(1.-exp(-dt*7.))
	func _look(share: float) -> void:
		eyes.position = feet+Vector3.UP*height
		var way: Vector3 = (path[0] if path else looks)-feet
		eyes.rotation.y = lerp_angle(eyes.rotation.y,atan2(-way.x,-way.z),share)
	## storm.gd strikes by the same clock, from the same quarters of the sky.
	func _storm(dt: float) -> void:
		flash -= dt
		rumble -= dt
		if flash<=0.:
			flash = randf_range(32.,69.)/(.57+night.rain*.74)
			rumble = randf_range(1.8,4.7)
		if rumble>0.: return
		rumble = INF
		var angle: float = Lightning.BANKS[flashes%Lightning.BANKS.size()]
		flashes += 1
		note("thunder","")
		ear.thunder_at(Vector3(sin(angle),0.,-cos(angle))*13.2+Vector3.UP*5.41)
	## What stands on her screen: what is to be done, and what she can answer. An empty one
	## means that it is gone. Both for whoever lays pictures over the recording.
	func _reads() -> void:
		var goal: String = night._goal()
		if goal!=_goal:
			_goal = goal
			note("goal",goal)
		var answers := " / ".join(night.offered.values())
		if answers!=_answers:
			_answers = answers
			note("answers",answers)
		var rings: String = night.ringing if receiver!=night.ringing else ""
		if rings!=_rings:
			rang = 0.
			_rings = rings
			note("rings",rings)
		var booth: String = "ringing" if night.state.box=="ringing" else ""
		if booth!=_booth:
			_booth = booth
			note("booth",booth)
		if ear.there._peal>_peal and ear.there._peal>ear.there.PEAL-.1: note("peal","booth")
		_peal = ear.there._peal
		if night.power!=_mains:
			_mains = night.power
			note("mains","on" if _mains else "off")
		if night.state.get("open_line",false)!=_open:
			_open = not _open
			if _open: note("opens","radio")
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
				note("black","%.2f" % dark)
				ear.there.hush()
				inside = false
				super(what)
				if to=="yard": arrive("landing")
				elif to=="station": arrive("south")
				elif eyes: eyes.transform = Transform3D(Basis.IDENTITY,CHAIR)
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
				# A dial tone, four keys, and then it connects.
				if receiver!="beige": ear.fx("pickup","beige")
				receiver = "beige"
				ear.there.later(.35,func() -> void: ear.fx("dial"))
				var number := what.get_slice(":",1)
				for i in number.length(): ear.there.later(1.5+.36*i,func() -> void: ear.fx("dial_"+number[i]))
				_dials = 1.7+.36*number.length()
				ear.there.later(_dials-.1,func() -> void: ear.fx("click"))
				_dialled = what
				rest = _dials+.1
			"say":
				ear.fx("click")
				super(what)
			"did":
				if what.begins_with("did:torch"): ear.fx("switch")
				super(what)
			"help":
				if night.state.place: ear.fx("radio_key")
				super(what)
			"place":
				if what=="place:box_lift": ear.fx("pickup","beige")
				super(what)
			_: super(what)
		show()

var _silent := AudioStreamPlayer.new()

func _initialize() -> void: _listen.call_deferred()

## In movie mode every frame is a sixtieth of a second, for the game and for the sound.
var _film := OS.has_feature("movie")
var _frames := 0

func _heard_so_far() -> float:
	if _film: return _frames/60.
	return _silent.get_playback_position()+AudioServer.get_time_since_last_mix() if _silent.playing else 0.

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
	if scene not in FROM_THE_FIRST_RING:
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
	she.eyes = camera
	she.last = LAST.get(scene,"")
	if data: night.restore(data.shift)
	night.first_part = scene=="first"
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
	she.early = false
	var plan := []
	var idle := -6.1 if scene in FROM_THE_FIRST_RING else 0.	# It rings a second time before she can see the telephone.
	var pace := 1.6
	var last := Time.get_ticks_usec()
	var over := INF
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := 1./60. if _film else minf(.1,.000001*(now-last))
		last = now
		_frames += 1
		she.tick(dt)
		over -= dt
		if over<=0. or _heard_so_far()>most or night.ending!="": break
		if is_inf(over) and (she.over or night.state.list=="house"):
			over = 3.5	# Two seconds of the open room, and hear.sh fades the rest.
		if she.over: continue	# She sits still and listens.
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
			for answer in SAYS:
				if plan[0].begins_with("say:") and night.offered.has(answer): plan[0] = "say:"+answer
			if she.goes(plan[0]) or plan[0] in ["red","beige"] and she.rang<RINGS: continue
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
