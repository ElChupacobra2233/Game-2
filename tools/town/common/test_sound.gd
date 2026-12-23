extends SceneTree
## The rules of his voice and of the pipe behind him, without a picture.
##
##     godot --headless --path game -s ../tools/town/common/test_sound.gd
##
## Time is counted here and not on a clock: an hour of the night takes a second.

const Mixer := preload("res://sound/sound.gd")
const STEP := 1./60.
const HOME := {"place":"","rain":.8}
const YARD := {"place":"yard","grounds":true,"rain":.8}
const SCHOOL := {"place":"school","echo":.5,"rain":.8}
const RIDE := {"place":"ride","echo":.12,"rain":.8}

var ear
var camera := Camera3D.new()
var failed := 0
var now := 0.
var knocks := []	# [seconds, which, where]
var said := []

func _initialize() -> void: _run.call_deferred()

func check(good: bool, what: String) -> void:
	if good: return
	failed += 1
	push_error(what)

func _struck(which: String, at: Vector3) -> void: knocks.append([now,which,at])

func _all(which: String) -> Array: return knocks.filter(func(row): return row[1]==which)

func _pass(seconds: float) -> void:
	for i in roundi(seconds/STEP):
		now += STEP
		ear._process(STEP)

## The night as main.gd describes it in every frame.
func _be(where: Dictionary, night := {}) -> void:
	var state := where.duplicate()
	state.context = night
	ear.sync(state)

func _again(where: Dictionary, night := {}) -> void:
	ear.stop_voice()
	ear.reset_timeline()
	ear.there.pipe.reset()
	_be(where,night)
	_pass(.5)
	knocks.clear()
	now = 0.

## He says something of this length. There is no recording: captions have to do.
func _says(seconds: float, id := "t_none_0", channel := "speaker", last := true) -> void:
	ear.voice(id,"Voice",channel,last)
	_pass(seconds)
	ear.stop_voice()

func _onset(path: String) -> float:
	var playback: AudioStreamPlayback = load(path).instantiate_playback()
	playback.start()
	var frames := playback.mix_audio(1.,9600)
	var top := 0.
	for each in frames: top = maxf(top,absf(each.x))
	for i in frames.size():
		if absf(frames[i].x)>top*.25: return i/AudioServer.get_mix_rate()
	return -1.

func _run() -> void:
	var before := AudioServer.bus_count
	root.add_child(camera)
	camera.position = Vector3(0,1.5,1.24)
	camera.current = true
	ear = Mixer.new()
	root.add_child(ear)
	ear.set_process(false)
	ear.there.pipe.struck.connect(_struck)
	ear.sound_caption.connect(func(text): said.append(text))
	check(AudioServer.bus_count==before+5,"The two old nights get buses of the town")
	await process_frame
	_desk()
	_away()
	_fixed()
	_key_t()
	_favour()
	_call_box()
	_wall()
	_same_line()
	_clocks()
	_boots()
	_rain()
	_old_nights()
	await ear.drain()
	ear.queue_free()
	ear = null
	await process_frame
	await process_frame
	check(AudioServer.bus_count==before,"A bus was left behind")
	print("Sound of the town: ","PASS" if failed==0 else "%d FAILED" % failed)
	quit(1 if failed else 0)

# At the desk the real one comes first. ----------------------------------------

func _desk() -> void:
	_again(HOME)
	_pass(120.)
	check(_all("real").size() in range(9,24),"The pipe outside does not knock all night: %d in two minutes" % _all("real").size())
	check(_all("his").is_empty(),"The pipe behind him knocks although he says nothing")
	_again(HOME)
	_says(120.)
	var real := _all("real")
	var his := _all("his")
	check(his.size() in range(17,38),"%d knocks behind him in two minutes" % his.size())
	check(real.size()==his.size(),"At the desk the real one and his do not go together")
	for i in mini(real.size(),his.size()): check(is_equal_approx(real[i][0],his[i][0]),"His did not start with the real one")
	for each in ["phone","speaker","radio","loudspeaker"]:
		var late := _onset("res://sound/town/common/pipe_%s.ogg" % each)-_onset("res://sound/field/downspout.ogg")
		check(absf(late-.1)<.012,"Behind the %s it comes %.3f s after the real one" % [each,late])
	knocks.clear()
	_pass(3.)
	check(_all("his").is_empty(),"At the desk he leaves a knock behind")

# Out there only his is left. ---------------------------------------------------

func _away() -> void:
	for place in [SCHOOL,RIDE]:
		_again(place)
		_pass(60.)
		check(knocks.is_empty(),"Out there something knocks although nobody speaks")
		_says(120.,"t_none_0","radio")
		check(_all("real").is_empty(),"The real pipe is heard two kilometres away")
		var his := _all("his")
		check(his.size() in range(16,38),"%d knocks behind him out there in two minutes" % his.size())
		for i in range(1,his.size()):
			var gap: float = his[i][0]-his[i-1][0]
			check(gap>3. and gap<7.2,"%.2f s between two knocks" % gap)
		knocks.clear()
		now = 0.
		_pass(90.)
		check(_all("his").size()==1,"%d knocks after he has stopped" % _all("his").size())
		if knocks: check(absf(now_of(0)+.1-.5)<.03,"The last knock comes %.2f s after his last word" % (now_of(0)+.1))
	# Two sentences are one speech. Only after the second one he has stopped.
	_again(SCHOOL)
	ear.voice("t_none_0","Voice","radio",false)
	_pass(.4)
	ear.stop_voice()
	_pass(.16)
	knocks.clear()
	ear.voice("t_none_1","Voice","radio",true)
	_pass(.4)
	check(knocks.is_empty(),"A knock between two sentences")
	ear.stop_voice()
	# Somebody else answers him. He is still there.
	ear.voice("t_none_2","Owen","local")
	_pass(3.)
	check(_all("his").size()==1,"The knock after his last word is missing when another answers")
	ear.stop_voice()
	_pass(9.)
	check(_all("his").size()==1,"The pipe knocks behind somebody else")
	# A recording has silence at its end. His last word counts, not the file.
	_again(SCHOOL)
	ear._takes = {"t_none_3":{"said":.8}}
	_says(3.,"t_none_3","radio")
	_pass(4.)
	check(_all("his").size()==1 and absf(now_of(0)+.1-1.3)<.03,"The knock waits for the end of the file: %s" % [knocks])
	ear._takes = null

func now_of(index: int) -> float: return knocks[index][0]

# In its clip the real one is still. His never is. -------------------------------

func _fixed() -> void:
	_again(HOME,{"pipe_fixed":true})
	_pass(120.)
	check(knocks.is_empty(),"The pipe knocks in its clip")
	_says(60.)
	check(_all("real").is_empty(),"The pipe knocks in its clip while he speaks")
	check(_all("his").size()>7,"Pushing the pipe into its clip has silenced the one behind him")
	knocks.clear()
	now = 0.
	_pass(30.)
	check(_all("his").size()==1 and absf(now_of(0)+.1-.5)<.03,"With the pipe in its clip nothing knocks after his last word")

func _key_t() -> void:
	for row in [[HOME,{},["real","his"]],[HOME,{"pipe_fixed":true},["his"]],[SCHOOL,{},["his"]]]:
		_again(row[0],row[1])
		said.clear()
		ear.fx("pipe")
		check(knocks.map(func(each): return each[1])==row[2],"Key T: %s" % [knocks])
		check(not ear._speech.playing,"Key T brought a word")
		check(said.size()==1,"Key T says nothing to somebody who cannot hear it")

## "Thank you. That's been driving me up the wall." Five seconds without a word.
func _favour() -> void:
	_again(YARD,{"pipe_fixed":true})
	_says(3.,"t_yard_pipe_0","radio")
	knocks.clear()
	now = 0.
	_pass(5.)
	check(_all("real").is_empty() and _all("his").size()==3,"He thanks her and it does not go on knocking: %s" % [knocks])

# Beside her in the call box, and along the wall in the end. --------------------

func _call_box() -> void:
	_again(YARD,{"box":"lifted"})
	camera.position = Vector3(-8.15,1.55,1.9)
	_says(40.,"t_none_0","phone")
	var beside := _all("beside")
	check(beside.size()>4 and _all("his").is_empty(),"In the call box it does not knock beside her")
	for row in beside: check(row[2].distance_to(camera.position)<1. and row[2].is_equal_approx(beside[0][2]),"The knock in the call box wanders")
	_says(20.,"t_none_0","radio")
	check(not _all("his").is_empty(),"On the radio the call box has nothing to do with it")
	camera.position = Vector3(0,1.5,1.24)

func _wall() -> void:
	var path := PackedVector3Array([Vector3(1.5,1.7,-1.6),Vector3(1.5,1.7,2.),Vector3(1.5,2.,4.3)])
	ear.there.pipe.along(path)
	_again(HOME,{"pipe_fixed":true,"finale":"still"})
	ear.fx("pipe")
	_pass(6.)
	var wall := _all("wall")
	check(_all("his").size()==1 and wall.size()>=7,"After \"All right.\" nothing runs along the wall")
	if wall.size()>1:
		check(wall[0][2].is_equal_approx(path[0]) and wall[-1][2].is_equal_approx(path[2]),"It does not run from the clock to the door")
		check(wall[-1][0]-wall[0][0]<4.,"It creeps along the wall")
	knocks.clear()
	_pass(60.)
	check(_all("wall").size()>=7 and _all("his").is_empty(),"It never runs by itself")
	_again(HOME,{"pipe_fixed":true})
	ear.fx("pipe")
	_pass(60.)
	check(_all("wall").is_empty(),"It runs along the wall before the end")

## Whatever he is heard through, the pipe comes out of the same thing.
func _same_line() -> void:
	var takes := {"phone":"phone","red":"phone","headset":"phone","speaker":"speaker","radio":"radio","intercom":"speaker","loudspeaker":"loudspeaker"}
	for channel in takes:
		for from in [Vector3.INF,Vector3(3.,1.2,-2.)]:
			_again(SCHOOL)
			if from!=Vector3.INF: ear.there.mouth(channel,from)
			ear.voice("t_none_0","Voice",channel)
			var way: Dictionary = ear.there.route(channel)
			var there: Node = ear.there
			ear.there.pipe._his()
			var player: Node = there.get_child(-1)
			check(player.bus==there.bus(way.bus),"The pipe behind the %s takes another way" % channel)
			check(player.stream.resource_path.get_file()=="pipe_%s.ogg" % takes[channel],"The pipe behind the %s was not made for it" % channel)
			if from==Vector3.INF: check(player is AudioStreamPlayer,"The %s is at her ear, the pipe is not" % channel)
			else: check(player is AudioStreamPlayer3D and player.position.is_equal_approx(from),"The %s hangs there, the pipe does not" % channel)
			ear.there.hush()

## What has begun to sound in the town since the last look: [recording, where].
func _heard() -> Array:
	var out := []
	for player in ear.there.get_children():
		if player==ear.there._placed or player.has_meta("heard"): continue
		player.set_meta("heard",true)
		out.append([player.stream.resource_path.get_file().get_basename(),player.position if player is AudioStreamPlayer3D else Vector3.INF])
	return out

# One clock is close and hard, the others answer. --------------------------------

func _clocks() -> void:
	for row in [[HOME,Vector3(0,1.3,1.08),0],[HOME,Vector3(.6,1.5,6.4),1]]:
		_again(row[0])
		camera.position = row[1]
		_heard()
		ear.fx("clack")
		var first := _heard()
		check(first.size()==1 and first[0][0].begins_with("clack") and not first[0][0].begins_with("clack_"),"No hard clack: %s" % [first])
		if first: check(first[0][1].is_equal_approx(ear.there.CLOCKS[row[2]]),"The wrong clock is the near one")
		_pass(.4)
		var answers := _heard()
		check(answers.size()==2,"%d clocks answer at home" % answers.size())
		for each in answers: check(each[0].begins_with("clack_far") and not each[1].is_equal_approx(first[0][1]),"A clock answers itself")
	camera.position = Vector3(0,1.5,1.24)
	_again(SCHOOL)
	var hang := [Vector3(-700,3,-100),Vector3(-690,3,-100),Vector3(-700,3,-80)]
	ear.there.clocks(hang)
	_heard()
	ear.fx("clack")
	_pass(.4)
	check(_heard().size()==3,"The clocks of a place do not jump")
	ear.there.hush()
	_pass(1.)
	_heard()
	ear.fx("clack")
	_pass(.4)
	var far := _heard()
	check(far.size()==1 and far[0][0].begins_with("clack_town"),"Without a clock near nothing comes across the water")
	# Twenty minutes in four seconds.
	_again(HOME)
	_heard()
	var most := 0
	for i in 20:
		ear.fx("clack")
		_pass(.2)
		most = maxi(most,ear.there.get_child_count())
	check(_heard().size()<=42,"Every clock rattles at full tilt")
	# The hand trembles at 50, once a second.
	var beats := 0
	for i in 240:
		var state := HOME.duplicate()
		state.second_hand = 50.+.6*exp(-9.*fmod(i/60.,1.))*cos(41.*fmod(i/60.,1.))
		ear.sync(state)
		beats += _heard().filter(func(each): return each[0].begins_with("twitch")).size()
	check(beats in [3,4],"The second hand twitches %d times in four seconds" % beats)

func _boots() -> void:
	_again(YARD)
	for kind in ear.there.TREAD:
		_heard()
		var before := {}
		for i in 6:
			ear.tread(kind,false)
			var step := _heard()
			check(step.size()==1 and step[0][0].begins_with(kind),"A step on %s sounds like %s" % [kind,step])
			if step: before[step[0][0]] = true
		check(before.size()>1,"Every step on %s is the same" % kind)
	for row in [[.0,"gravel"],[.16,"water"],[.59,"deep"]]:
		ear.there.wade(row[0])
		_heard()
		ear.tread("gravel",false)
		check(_heard()[0][0].begins_with(row[1]),"%.2f m of water do not sound like %s" % row)
	ear.there.hush()
	_heard()
	ear.tread("gravel",false)
	check(_heard()[0][0].begins_with("gravel"),"The water has come along into the next place")

func _bed_of(id: String) -> float: return ear.there._beds[id].volume_linear if ear.there._beds.has(id) else 0.

func _rain() -> void:
	var there: Node = ear.there
	_again(HOME)
	_pass(3.)
	check(there._beds.is_empty() and ear._tracks.roof.volume_linear>.1,"At home the rain of a place is heard")
	for row in [[YARD,"rain_open",""],[SCHOOL,"rain_in_school","rain_open"],[RIDE,"",""]]:
		_be(row[0])
		_pass(4.)
		check(ear._tracks.roof.volume_linear<.01,"The roof of the station is heard out there")
		check(there._beds.size()==(1 if row[1]!="" else 0),"%s in the %s" % [there._beds.keys(),row[0].place])
		if row[1]!="": check(_bed_of(row[1])>.3,"No rain in the %s" % row[0].place)
	# She steps out of the school, and the one becomes the other.
	_be(SCHOOL)
	_pass(4.)
	var out := SCHOOL.duplicate()
	out.echo = -1.
	_be(out)
	_pass(.35)
	check(_bed_of("rain_open")>.05 and _bed_of("rain_in_school")>.05,"The rain jumps at the door")
	_pass(4.)
	check(_bed_of("rain_open")>.5 and _bed_of("rain_in_school")==0.,"The rain of the corridor goes on outside")
	there.rain("rain_forest","rain_in_cells")
	_pass(4.)
	check(_bed_of("rain_forest")>.5 and _bed_of("rain_open")==0.,"A place cannot choose its rain")
	out.rain = 0.
	_be(out)
	_pass(5.)
	check(there._beds.is_empty(),"It has stopped raining and goes on")
	there.hush()
	_be(HOME)
	_pass(4.)
	check(there._beds.is_empty() and ear._tracks.roof.volume_linear>.1,"The rain at home does not come back")
	ear.fx("bolt")
	check(_heard()[-1][0]=="bolt","No bolt")

func _old_nights() -> void:
	ear.stop_voice()
	ear.reset_timeline()
	ear.there.pipe.reset()
	ear.sync({"rain":.8})
	knocks.clear()
	_pass(300.)
	check(knocks.is_empty(),"The old nights have the new pipe")
