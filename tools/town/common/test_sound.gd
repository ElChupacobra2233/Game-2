extends SceneTree
## The rules of his voice and of the pipe behind him, without a picture.
##
##     godot --headless --path game -s ../tools/town/common/test_sound.gd
##
## Time is counted here and not on a clock: an hour of the night takes a second.

const Mixer := preload("res://sound/sound.gd")
const STEP := 1./60.
const SPOKEN := "t_intro_first_0"	# One recording that is there.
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
	# Nothing ends by itself while no frame passes. Hundreds of knocks would choke the mixer.
	for each in ear.there.get_children():
		if each!=ear.there._placed and each!=ear.there._second and each not in ear.there._beds.values(): each.free()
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
	# First of all, because it needs the real clock. What follows gives the mixer
	# hundreds of players in one frame, and after that a second can take ten.
	await _channels()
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
	_on_the_way()
	_in_the_truck()
	_brackets()
	_near()
	_silence()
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

## Real time, for what only the mixer knows. The frame before may have been a long one.
func _really(seconds: float) -> void:
	for i in 3: await process_frame
	await create_timer(seconds).timeout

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
	for channel: String in takes:
		for from in [Vector3.INF,Vector3(3.,1.2,-2.)]:
			_again(SCHOOL)
			if from!=Vector3.INF: ear.there.mouth(channel,from)
			check(ear.voice(SPOKEN,"Voice",channel)>.5,"%s is not there" % SPOKEN)
			var voice: Node = ear._speech
			ear.there.pipe._his()
			var player: Node = ear.there.get_child(-1)
			check(player.bus==voice.bus,"The pipe behind the %s takes another way" % channel)
			check(player.stream.resource_path.get_file()=="pipe_%s.ogg" % takes[channel],"The pipe behind the %s was not made for it" % channel)
			if from==Vector3.INF: check(player is AudioStreamPlayer and voice is AudioStreamPlayer,"The %s is not at her ear" % channel)
			else: check(player.position.is_equal_approx(from) and voice.position.is_equal_approx(from),"The %s does not hang where the place says" % channel)
			ear.there.hush()
			ear.stop_voice()

# What a voice comes out of. -----------------------------------------------------

func _channels() -> void:
	var there: Node = ear.there
	_again(HOME)
	ear.voice(SPOKEN,"Voice","speaker")
	check(ear._speech is AudioStreamPlayer3D and ear._speech.position.is_equal_approx(there.DESK),"The speaker of the telephone is not on the desk")
	ear.voice(SPOKEN,"Voice","phone")
	check(ear._speech==ear._handset and ear._handset.bus==ear._buses.speech,"The receiver is not at her ear")
	ear.voice(SPOKEN,"Voice","headset")
	check(ear._handset.bus==there.bus("cans"),"The headset is a receiver")
	ear.voice(SPOKEN,"Voice","radio")
	check(ear._handset.bus==there.bus("shoulder"),"The radio is not on her shoulder")
	ear.voice("bus_river_1")
	check(ear._handset.bus==ear._buses.speech,"An old line has stayed on the radio")
	# Whoever was recorded for a small loudspeaker or behind a door needs no second one.
	there.mouth("door",Vector3(1.,1.,1.))
	there.mouth("intercom",Vector3(1.,1.,1.))
	for row in [["door","door","there"],["door","local","wall"],["intercom","phone","there"],["intercom","local","set"],["loudspeaker","loudspeaker","there"],["loudspeaker","local","horn"]]:
		check(there.route(row[0],row[1]).bus==row[2],"%s through the %s goes to %s" % [row[1],row[0],there.route(row[0],row[1]).bus])
	there.hush()
	check(ear.recorded_for("t_house_both_0")=="phone" and ear.recorded_for("t_line_seven_0")=="headset" and ear.recorded_for("bus_river_1")=="phone","What the lines were recorded for")
	# On the red line the word is there before it is said.
	ear.voice(SPOKEN,"Voice","red")
	check(there._second.playing and there._second.volume_linear<.15 and there._second.stream==ear._speech.stream,"Nothing runs ahead on the red line")
	await _really(.35)
	var ahead: float = there._second.get_playback_position()-ear._speech.get_playback_position()
	check(absf(ahead-there.AHEAD)<.03,"%.3f s ahead on the red line" % ahead)
	ear.stop_voice()
	check(not there._second.playing,"She hangs up and the line whispers on")
	ear.voice(SPOKEN,"Voice","phone")
	check(not there._second.playing,"The beige line runs ahead as well")
	# "I'm right here." Any recording will do as long as his is not made yet.
	_again(SCHOOL)
	there.BOTH_FOR_TEST = [SPOKEN.trim_prefix("t_").left(-2)]
	ear.voice(SPOKEN,"Voice","phone")
	await _really(.35)
	var one: Node = ear._speech
	var two: Node = there._second
	check(one.playing and two.playing and one.stream==two.stream,"Only one of them says it")
	check(one.bus==there.bus("held") and two.bus==there.bus("shoulder"),"Both of them are the same thing")
	check(one.get_playback_position()>.1 and absf(one.get_playback_position()-two.get_playback_position())<.001,"%.4f s apart" % (one.get_playback_position()-two.get_playback_position()))
	there.BOTH_FOR_TEST = []
	check("house_both" in there.BOTH,"house_both comes out of one thing")
	ear.stop_voice()

## In the truck he speaks out of the dash, the pipe with him, and never on a stroke
## of the wipers.
func _in_the_truck() -> void:
	var there: Node = ear.there
	_again(RIDE)
	ear.voice(SPOKEN,"Voice","radio")
	check(ear._speech is AudioStreamPlayer and ear._speech.bus==there.bus("dash"),"The radio of the truck hangs on her shoulder")
	ear.stop_voice()
	_again(SCHOOL)
	check(there.route("radio").bus==there.bus("shoulder") or there.route("radio").bus=="shoulder","The dash follows her into the school")
	for turns in [[.9,.9],[.74,.98],[1.35,1.35],[.5,.5]]:
		_again(RIDE)
		var strokes := []
		var next := .4
		var count := 0
		var line := 2.
		for i in roundi(240./STEP):
			_pass(STEP)
			next -= STEP
			if next<=0.:
				# Now and then the frame comes late.
				next += turns[count%2]+randf_range(-.01,.01)
				count += 1
				there.beat()
				strokes.append(now)
			line -= STEP
			if line<=0.:
				line = randf_range(5.,16.)
				ear.stop_voice()
				there.pipe.begins("t_ride_0",there.route("radio"),true,randf_range(1.2,4.))
		var his := knocks.filter(func(each): return each[1]=="his").map(func(each): return each[0]+there.pipe.LATE)
		var nearest := INF
		for at in his:
			for stroke in strokes: nearest = minf(nearest,absf(at-stroke))
		check(his.size()>18,"He knocks %d times in four minutes of driving" % his.size())
		check(nearest>=minf(.18,.26*turns.min()),"The pipe comes %.3f s from a stroke, wipers %s" % [nearest,turns])
		print("  wipers %s: %d knocks, the nearest %.2f s from a stroke" % [turns,his.size(),nearest])

## Every sound in square brackets is heard, and long enough for its words.
func _brackets() -> void:
	var script: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/lines.json"))
	var found := 0
	for scene in script:
		for row in script[scene]:
			if row.get("cue","")=="": continue
			found += 1
			_again(SCHOOL if row.channel=="loudspeaker" else HOME)
			_heard()
			var seconds: float = ear.voice(row.id,"",row.channel,false)
			var words: float = clampf(row.text.length()/19.,1.5,5.)
			check(seconds>=words-.01 and seconds<9.,"%s takes %.1f s and needs %.1f" % [row.id,seconds,words])
			if ResourceLoader.exists(ear.take_path(row.id)): continue
			if ear.there.ABOUT.has(row.cue):
				var heard := _heard()
				check(heard.size()==1 and heard[0][0]==row.cue,"%s is %s" % [row.cue,heard])
			else: check(ear._speech==ear._handset and ear._speech.stream.resource_path.get_file()==row.cue+".ogg","%s is not on the wire" % row.cue)
	check(found>=20,"Only %d sounds in brackets" % found)
	ear.stop_voice()

## What a place calls -6 dB stays that, however near she comes.
func _near() -> void:
	_again(SCHOOL)
	var at: Vector3 = camera.global_position+Vector3(.4,0,0)
	var player: Node = ear.there.shot(ear.there.COMMON % "cup_down",at,-6.)
	check(player.max_db<=-6. and player.volume_db<=-6.,"Close by it is louder than the place has said")
	ear.there.mouth("speaker",at)
	ear.voice(SPOKEN,"Voice","speaker")
	ear.there.pipe._his()
	var knock: Node = ear.there.get_child(-1)
	check(absf((ear._speech.max_db-knock.max_db)-(ear._speech.volume_db-knock.volume_db))<.01,"Close to the loudspeaker the pipe is louder against his voice")

func _on_the_way() -> void:
	for way in ["station>yard","station>ride","ride>station","yard>ride","ride>school","school>ride","yard>station","exchange>poles","poles>yard","blank>station:back"]:
		_again(HOME)
		_heard()
		ear.aboard = 0
		var dark: float = ear.travel(way)
		check(dark>.9 and dark<4.4,"%s is black for %.1f s" % [way,dark])
		var names := []
		for i in roundi((dark+1.)/STEP):
			# The place that is left is gone in the same moment.
			if i==1: ear.there.hush()
			_pass(STEP)
			for each in _heard(): names.append(each[0])
		check(names.size()>=2 and names.any(func(each): return each.left(5) in ["water","concr","tile0","tile1","tile2","tile3"]),"%s sounds like %s" % [way,names])
		check(("bolt" in names)==("station" in way),"%s and the bolt: %s" % [way,names])

	# The rain stays until the door is shut, and the hall until it is open.
	_again(YARD)
	_pass(4.)
	ear.travel("yard>ride")
	_be(RIDE)
	_pass(1.6)
	check(_bed_of("rain_open")>.5,"She is still in the rain, and it has stopped")
	_pass(2.6)
	check(_bed_of("rain_open")<.05,"It rains on in the truck after the door is shut")
	# The next place is loaded in one long frame. No door has shut in it.
	_again(YARD)
	_pass(4.)
	ear.travel("yard>ride")
	_be(RIDE)
	ear.there.frame(3.)
	check(ear.there._hold>1.,"The rain has stopped while the next place was loaded")
	ear.there.hush()
	_again(HOME)
	_pass(4.)
	ear.travel("station>yard")
	_be(YARD)
	_pass(.7)
	check(ear._tracks.roof.volume_linear>.1 and _bed_of("rain_open")<.05,"Out in the yard before the bolt has been turned")
	_pass(2.)
	check(ear._tracks.roof.volume_linear<.01 and _bed_of("rain_open")>.5,"The door is open and it does not rain")
	# Two people get in, and neither of them through the other one's door.
	for way in ["station>ride","ride>school"]:
		_again(HOME)
		ear.there.hush()
		ear.aboard = 1
		var dark: float = ear.travel(way)
		check(dark<4.6,"%s with somebody aboard is black for %.1f s" % [way,dark])
		var doors: Array = ear.there._on_the_way.filter(func(row): return row[1].get_file()=="door.ogg")
		check(doors.size()==2 and doors[0][3]=="shoulder" and doors[1][3]=="seat" and doors[1][2]<doors[0][2],"The doors of the truck: %s" % [doors])
		check(ear.there._on_the_way.any(func(row): return "engine" in row[1]),"%s and no engine" % way)
		for row in ear.there._on_the_way: check(ResourceLoader.exists(row[1]),"%s is missing" % row[1])
	ear.there.hush()
	ear.aboard = 0

func _silence() -> void:
	var there: Node = ear.there
	_again(SCHOOL)
	_pass(4.)
	ear.only("rain",1.)
	_pass(2.5)
	check(_bed_of("rain_in_school")>.3,"The rain was to stay")
	ear.only("clock",1.)
	_pass(3.)
	check(there._beds.is_empty(),"The rain goes on under the silence")
	ear.back(1.)
	_pass(3.)
	check(_bed_of("rain_in_school")>.3,"The rain does not come back")
	# "Is somebody coming?" And then there is only the rain on the windows.
	for left in [false,true]:
		_again({"place":"exchange","echo":.4,"rain":.8})
		var hum: int = 9000
		there.loop(hum,there.COMMON % "gutter",Vector3.INF,12.,0.)
		_pass(3.)
		check(there._loops[hum].now>.5,"The room of the exchange is silent before he asks")
		ear.voice("t_line_seven_0","Owen","headset")
		_pass(8.)
		check(there._loops[hum].now<.01 and _bed_of("rain_in_school")>.3,"After line seven the room goes on")
		ear.voice("t_line_seven_a_0","Owen","headset")
		_pass(3.)
		check(there._loops[hum].now<.01,"His okay brings the room back")
		if left:
			there.stop(hum)
			there.hush()
		else: ear.voice("t_exchange_sirens_0","Voice","headset")
		_pass(12.)
		check(there._still==0.,"The silence of the exchange goes with her")
		if not left: check(there._loops[hum].now>.5,"The room does not come back with the sirens")
		there.stop(hum)
		_pass(4.)
	for i in 6: there.siren(i)
	check(_heard().filter(func(each): return each[0].begins_with("valley_siren")).size()==6,"Six sirens")
	# At home, when the bolt has stayed: a clock that goes, and nothing else.
	_again(HOME,{"finale":"still","pipe_fixed":true})
	_pass(3.)
	check(ear._tracks.hum.volume_linear>.05 or ear._tracks.roof.volume_linear>.1,"The room is silent too early")
	_be(HOME,{"finale":"dawn","pipe_fixed":true})
	_pass(9.)
	for id in ear._tracks: check(ear._tracks[id].volume_linear<.001 or not ear._tracks[id].playing,"%s goes on in the last scene" % id)
	check(there.left("clock")==1. and there.left("rain")==0.,"The clock does not go on in the last scene")
	_be(HOME,{"finale":"kit","pipe_fixed":true})
	_pass(9.)
	check(ear._tracks.roof.volume_linear>.1,"The room does not come back")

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
