extends SceneTree
## The rules of his voice and of the pipe behind him, without a picture.
##
##     godot --headless --path game -s ../tools/town/common/test_sound.gd [-- NAME ...]
##
## Time is counted here and not on a clock: an hour of the night takes a second.

const Mixer := preload("res://sound/sound.gd")
const STEP := 1./60.
const SPOKEN := "t_intro_first_0"	# One recording that is there.
const HOME := {"place":"","rain":.8}
const YARD := {"place":"yard","grounds":true,"rain":.8}
const SCHOOL := {"place":"school","echo":.5,"rain":.8}
const RIDE := {"place":"ride","echo":.12,"rain":.8}

const ALL := ["channels","desk","planted","away","fixed","still_there","called","dark","key_t","favour","call_box","wall","same_line","clocks","boots",
	"rain","on_the_way","in_the_truck","brackets","near","booth","silence","old_nights"]

var _stale := 0.
var ear
var camera := Camera3D.new()
var failed := 0
var now := 0.
var knocks := []	# [seconds, which, where, how loud]
var said := []

func _initialize() -> void: _run.call_deferred()

func check(good: bool, what: String) -> void:
	if good: return
	failed += 1
	push_error(what)

func _struck(which: String, at: Vector3) -> void: knocks.append([now,which,at,ear.there.get_child(-1).volume_linear if which!="real" else 0.])

func _all(which: String) -> Array: return knocks.filter(func(row): return row[1]==which)

func _pass(seconds: float) -> void:
	for i in roundi(seconds/STEP):
		now += STEP
		ear._process(STEP)
		_stale += STEP
		if _stale>30.: _sweep()

## No frame passes, so nothing ends by itself, and the mixer would have hundreds at once.
## What began more than thirty of these seconds ago is long over.
func _sweep() -> void:
	_stale = 0.
	var there: Node = ear.there
	for each in there.get_children()+ear.get_children().filter(func(one): return one.has_meta("transient")):
		if each in [there,there._placed,there._second] or each in there._beds.values(): continue
		if there._loops.values().any(func(row): return row.player==each) or there._asides.any(func(row): return row.player==each): continue
		if each.has_meta("stale"): each.free()
		else: each.set_meta("stale",true)

## The night as main.gd describes it in every frame.
func _be(where: Dictionary, night := {}) -> void:
	var state := where.duplicate()
	state.context = night
	if not state.has("time"): state.time = 60.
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
	for each in OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else ALL:
		var began := Time.get_ticks_msec()
		await call("_"+each)
		if OS.get_cmdline_user_args(): print("  %-13s %5.1f s" % [each,.001*(Time.get_ticks_msec()-began)])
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
	# Nobody with a siren is left, and the desk radio is dead.
	_again(HOME)
	for id in ["siren","bleed","downspout"]: check(not ear._available(id),"The old %s comes in the new night" % id)
	_says(120.)
	var real := _all("real")
	var his := _all("his")
	check(his.size() in range(17,38),"%d knocks behind him in two minutes" % his.size())
	check(real.size()==his.size(),"At the desk the real one and his do not go together")
	for i in mini(real.size(),his.size()): check(is_equal_approx(real[i][0],his[i][0]),"His did not start with the real one")
	for each in ["phone","speaker","radio","loudspeaker"]:
		var late := _onset("res://sound/town/common/pipe_%s.ogg" % each)-_onset("res://sound/field/downspout.ogg")
		check(absf(late-.1)<.012,"Behind the %s it comes %.3f s after the real one" % [each,late])
	# He has said his last word and does not hang up. What goes on is what went on before.
	for i in 12:
		_again(HOME)
		_says(randf_range(2.,9.))
		_leaves("At the desk")
		real = _all("real")
		his = _all("his")
		for row in his: check(real.any(func(each): return is_equal_approx(each[0],row[0])),"At the desk his knocks without the real one")
		check(his.is_empty() or his[0][0]<3.1,"At the desk the first one after his last word comes after %.1f s" % (now_of(0) if knocks else 99.))

## Six seconds as while he spoke, then two that go away, and then nothing for a minute.
func _leaves(where: String) -> void:
	knocks.clear()
	now = 0.
	_pass(60.)
	var his := _all("his")
	check(his.size() in range(3,6),"%s: %d knocks after his last word" % [where,his.size()])
	if his.size()<3: return
	var usual: float = his[0][3]
	for row in his.slice(0,-2): check(row[0]<6.1 and is_equal_approx(row[3],usual),"%s: it goes away too early: %s" % [where,his])
	for i in 2:
		var row: Array = his[i-2]
		check(row[0]>5.9 and row[0]<20. and is_equal_approx(row[3],usual*ear.there.pipe.FADES[i]),"%s: it does not go away: %s" % [where,his])
	for i in range(1,his.size()): check(his[i][0]-his[i-1][0]<7.4,"%s: %.1f s without a knock while he is there" % [where,his[i][0]-his[i-1][0]])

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
		_leaves("Out there")
		if knocks: check(absf(now_of(0)+.1-.5)<.03,"The knock after his last word comes after %.2f s" % (now_of(0)+.1))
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
	# Somebody in the room answers him. He is still on the radio, and he goes.
	ear.voice("t_none_2","Owen","local")
	_pass(3.)
	check(_all("his").size()==1,"The knock after his last word is missing when another answers")
	_pass(60.)
	check(_all("his").size() in range(3,6),"%d knocks from the radio while another speaks" % _all("his").size())
	ear.stop_voice()
	# But two do not speak out of one thing. Nothing of his is behind the others.
	for row in [["phone","Cal","phone"],["red","Owen","red"],["speaker","Cal","speaker"],["radio","Vega","radio"],["headset","Joe","headset"],["phone","Owen","red"]]:
		_again(SCHOOL)
		_says(4.,"t_none_0",row[0])
		knocks.clear()
		ear.voice("t_none_2",row[1],row[2])
		_pass(30.)
		check(knocks.is_empty(),"The pipe knocks behind %s: %s" % [row[1],knocks])
		ear.stop_voice()
	# A recording has silence at its end. His last word counts, not the file.
	_again(SCHOOL)
	ear._takes = {"t_none_3":{"said":.8}}
	_says(3.,"t_none_3","radio")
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
	_leaves("With the pipe in its clip")
	check(absf(now_of(0)+.1-.5)<.03,"With the pipe in its clip nothing knocks after his last word")

## What ends it is not his silence but the end of the line.
func _still_there() -> void:
	# Cut short, and a sentence later he goes on: one beat through all of it.
	_again(HOME)
	for i in 30:
		ear.voice("t_none_%d" % i,"Voice","speaker",i%3==2)
		_pass(randf_range(.4,3.))
		ear.stop_voice()
		_pass(randf_range(.16,2.6))
	var his := _all("his")
	for i in range(1,his.size()): check(his[i][0]-his[i-1][0]<7.2,"The pipe stops between two sentences for %.1f s" % (his[i][0]-his[i-1][0]))
	check(his.size()==_all("real").size(),"Between two sentences the real one knocks alone")
	# A receiver goes down. The loudspeaker on the desk has none.
	for row in [["phone",0],["red",0],["headset",0],["speaker",3],["radio",3]]:
		_again(HOME,{"pipe_fixed":true})
		_says(4.,"t_none_0",row[0])
		knocks.clear()
		ear.fx("hangup")
		_pass(30.)
		check(_all("his").size()>=row[1] and (row[1]>0 or knocks.is_empty()),"She hangs up on the %s: %s" % [row[0],knocks])
	# He is cut off in the middle of a word because she hangs up.
	_again(HOME,{"pipe_fixed":true})
	ear.voice("t_none_0","Voice","phone")
	_pass(1.)
	ear.fx("hangup")
	ear.stop_voice()
	knocks.clear()
	_pass(30.)
	check(knocks.is_empty(),"She hangs up on him, and the telephone knocks on in the cradle")
	# She goes away. The radio comes along, and in the truck it is the one in the dash.
	for row in [["speaker",0],["radio",2]]:
		_again(HOME,{"pipe_fixed":true})
		_says(4.,"t_none_0",row[0])
		_pass(1.)
		knocks.clear()
		_be(RIDE,{"pipe_fixed":true})
		_pass(30.)
		check(_all("his").size()>=row[1] and (row[1]>0 or knocks.is_empty()),"She drives away from the %s: %s" % [row[0],knocks])
		if row[1]: check(ear.there.pipe._way.bus=="dash","In the truck the radio knocks on her shoulder")
	# A loaded save: nobody is on the line yet.
	_again(HOME,{"pipe_fixed":true})
	ear.voice("t_none_0","Voice","speaker")
	_pass(1.)
	ear.reset_timeline()
	knocks.clear()
	_pass(30.)
	check(knocks.is_empty(),"A save is loaded, and he is still on the line of the last one")
	# While he is there the rain stays half as far away, and comes back when he goes.
	_again(HOME)
	_says(2.)
	_pass(3.)
	check(ear._duck>.62 and ear._duck<.74,"After his last word the room is at %.2f" % ear._duck)
	_pass(9.)
	check(ear._duck>.97,"The room does not come back: %.2f" % ear._duck)

## He has said that she is there. For three seconds the line is open: his key, the pipe
## behind him, the telephone outside. Then he says which telephone that is.
func _called() -> void:
	var steps: Array = load("res://town/night.gd").new()._steps("handover")
	var open: int = steps.find(["set","open_line",true])
	check(open>0 and steps.slice(open+1,open+4)==[["wait",3],["set","open_line",false],["say","yard_ring"]],"The opening has changed: %s" % [steps.slice(maxi(0,open),open+4)])
	for fixed in [false,true]:
		# It has been ringing outside for a while, and she stands in the dark.
		var dark: Dictionary = HOME.merged({"power":false,"lights":false})
		var night := {"list":"handover","radio":true,"open_line":false,"pipe_fixed":fixed,"box":"ringing"}
		_again(dark,night)
		_heard()
		_pass(4.5)
		# It would ring in the middle of it. While he says "There you are." it waits.
		_heard()
		ear.voice("t_intro_there_0","Voice","radio")
		knocks.clear()
		_pass(ear.length("t_intro_there_0"))
		ear.stop_voice()
		_pass(.17)
		check(knocks.is_empty(),"It knocks right before the line opens: %s" % [knocks])
		check(not _heard().any(func(each): return each[0] in ["radio_key","booth_ring_door"]),"The line opens too soon, or it rings into his words")
		said.clear()
		knocks.clear()
		now = 0.
		night.open_line = true
		# The fan, the ceiling and the drip have waited long enough, and have to wait on.
		ear._detail_rest = 0.
		ear._drip_at = 0.
		for id in ear._detail_at: ear._detail_at[id] = 0.
		_be(dark,night)
		check(_heard().map(func(each): return each[0]).count("radio_key")==1,"The line opens without a click")
		_pass(3.)
		var his := _all("his")
		check(his.size()==2 and absf(his[0][0]-.5)<.03 and his[1][0]<2.6,"Three seconds of open line: %s" % [knocks])
		check(_all("real").size()==(0 if fixed else 2),"The pipe outside in these three seconds: %s" % [knocks])
		check(said==["[ On the line, a pipe knocks. ]"],"In print: %s" % [said])
		check(not is_instance_valid(ear._detail) and ear._drip_at<=0.,"Something else is heard on the open line")
		check(_heard().map(func(each): return each[0]).count("booth_ring_door")==1,"He is going to say what rings there, and it has not rung once")
		check(ear._duck<.6,"The room does not step back for the open line")
		check(ear.there.pipe._way.bus==("shoulder"),"The line opens somewhere else than on the radio")
		# "That's the phone booth." The beat behind him is the one that was there before.
		var next: float = ear.there.pipe._gust
		night.open_line = false
		_be(dark,night)
		ear.voice("t_none_0","Voice","radio")
		check(is_equal_approx(ear.there.pipe._gust,next),"He begins, and the beat begins again")
		_pass(4.)
		check(not _heard().any(func(each): return each[0] in ["booth_ring_door","radio_key"]),"It rings again at once, or the line opens twice")
		check(_all("his").size()==(3 if next<4. else 2),"The beat has changed with his first word")
		while _all("his").size()<3 and now<15.: _pass(.5)
		check(is_equal_approx(his[0][3],ear.there.pipe.OPENLY*_all("his")[2][3]),"The open line is not plainer than behind his voice")
		ear.stop_voice()
	# She was quick, and it has begun to ring half a second before the line opens.
	var quick := {"list":"handover","radio":true,"open_line":false,"box":"ringing"}
	_again(HOME.merged({"power":false,"lights":false}))
	_heard()
	_be(HOME.merged({"power":false,"lights":false}),quick)
	_pass(.5)
	check(_heard().any(func(each): return each[0]=="booth_ring_door"),"It does not ring")
	quick.open_line = true
	_be(HOME.merged({"power":false,"lights":false}),quick)
	_pass(2.6)
	check(not _heard().any(func(each): return each[0]=="booth_ring_door"),"Two peals become one")
	_pass(.4)
	check(_heard().any(func(each): return each[0]=="booth_ring_door"),"It has not rung when he speaks of it")
	# In the first part nothing rings out there, he says nothing, and the light comes back.
	var first := {"list":"handover","radio":true,"open_line":false,"box":""}
	_again(HOME.merged({"power":false,"lights":false}))
	_be(HOME.merged({"power":false,"lights":false}),first)
	_heard()
	first.open_line = true
	knocks.clear()
	_be(HOME.merged({"power":false,"lights":false}),first)
	_pass(3.)
	check(_all("his").size()==2 and not _heard().any(func(each): return each[0]=="booth_ring_door"),"The open line without a telephone outside: %s" % [knocks])
	first.open_line = false
	_be(HOME.merged({"power":true,"lights":true}),first)
	var switch: Array = ear.get_children().filter(func(each): return each.get_meta("transient","")=="breaker")
	check(switch.size()==1,"The light comes back without a sound, or with two")
	for each in switch: each.free()
	_pass(1.5)
	for id in ["hum","transformer","tubes"]: check(ear._tracks[id].volume_linear>.05,"The light is there again, and no %s" % id)

## "Don't mind the knocking." There has to be some, and nobody may miss it: in the pauses
## of his two sentences, as loud as after he has thanked her.
func _planted() -> void:
	var pipe = ear.there.pipe
	_again(HOME)
	_says(20.,"t_none_0","speaker")
	var usual: float = _all("his")[0][3]
	for skipped in [false,true]:
		_again(HOME)
		said.clear()
		knocks.clear()
		now = 0.
		ear.voice("t_intro_room_0","Voice","speaker",false)
		var words: float = ear.said("t_intro_room_0")
		check(words>1.,"Nobody has written down where his last word ends")
		_pass(.4 if skipped else ear.length("t_intro_room_0"))
		ear.stop_voice()
		_pass(.17)
		var second := now
		ear.voice("t_intro_room_1","Voice","speaker")
		_pass(ear.length("t_intro_room_1"))
		ear.stop_voice()
		var his := _all("his")
		check(_all("real").size()==his.size() and his.all(func(row): return is_equal_approx(row[3],pipe.PLAINLY*usual)),"Somebody would miss it: %s" % [knocks])
		check(his.filter(func(row): return row[0]>=second).size()>=2,"He speaks of a knocking that is not there: %s" % [knocks])
		if not skipped:
			check(his.filter(func(row): return row[0]>=second-2.3 and row[0]<second).size()==2,"Nothing has knocked before he says it: %s" % [knocks])
			check(his.any(func(row): return row[0]>words and row[0]+.1<second),"Nothing knocks between his two sentences")
			for i in range(1,his.size()): check(absf(his[i][0]-his[i-1][0]-pipe.BEAT)<.03,"It is out of its beat")
		check(said==["[ A pipe knocks outside. ]"],"In print: %s" % [said])
		# And then it is as far away as ever.
		_pass(.17)
		knocks.clear()
		_says(20.,"t_intro_sheet_0","speaker")
		check(_all("his").size()>2 and _all("his").all(func(row): return row[3]<1.01*usual),"It stays loud: %s" % [knocks])

## The mains fail while she stands at the hook.
func _dark() -> void:
	var count := func(name: String) -> int: return _heard().filter(func(each): return each[0]==name).size()
	var lit: Dictionary = HOME.merged({"power":true,"lights":true})
	var dark: Dictionary = HOME.merged({"power":false,"lights":false})
	_again(lit)
	_pass(5.)
	_heard()
	var hums: Array = ["hum","transformer","tubes"]
	for id in hums: check(ear._tracks[id].volume_linear>.05,"There is no %s that could stop" % id)
	_be(dark)
	check(count.call("mains_out")==1,"The lights go out without a sound")
	_pass(.15)
	for id in hums: check(ear._tracks[id].volume_linear<.003,"The lights are out, and the %s goes on: %.3f" % [id,ear._tracks[id].volume_linear])
	check(ear._duck<.4,"She does not hold her breath")
	_pass(1.2)
	check(ear._motor<=0.,"The fan turns on without a current")
	_pass(3.)
	check(ear._duck>.9 and ear._tracks.roof.volume_linear>.05,"The rain does not come back: %.2f" % ear._duck)
	# The telephone outside would ring into the silence. It waits until the rain is there again.
	for before in [.3,2.,5.7]:
		_again(lit)
		var rings: Dictionary = {"list":"handover","box":"ringing"}
		_be(lit,rings)
		_pass(before)
		_heard()
		_be(dark,rings)
		_pass(1.9)
		check(count.call("booth_ring_door")==0,"The lights go out, and it rings into the silence (%.1f)" % before)
		_pass(1.2)
		check(count.call("booth_ring_door")==1,"The rain is back, and it does not ring (%.1f)" % before)
	_again(dark)
	# She is out in the yard when it comes back, and nobody hears that out there.
	_be(YARD.merged({"power":false,"lights":false}))
	_pass(1.)
	_heard()
	_be(YARD.merged({"power":true,"lights":true}))
	_pass(.5)
	check(count.call("mains_out")==0 and not ear.get_children().any(func(each): return each.get_meta("transient","")=="breaker"),"Out in the yard she hears the switch")
	_be(lit)
	_pass(3.)
	for id in hums: check(ear._tracks[id].volume_linear>.05,"She comes in, it is light, and there is no %s" % id)
	# A save in which it is dark already.
	ear.reset_timeline()
	_heard()
	_be(dark)
	_pass(.1)
	check(count.call("mains_out")==0,"A save is loaded, and the switch falls again")
	# The old nights keep their breaker.
	ear.reset_timeline()
	for power in [true,false]: ear.sync({"time":60.,"rain":.8,"power":power,"lights":power})
	check(count.call("mains_out")==0 and ear.get_children().any(func(each): return each.get_meta("transient","")=="breaker"),"The old nights have lost their breaker")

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
	# She pushes it into its clip. A save in which that is long done keeps still.
	_again(YARD)
	_heard()
	_be(YARD,{"pipe_fixed":true})
	_pass(.1)
	check(_heard().any(func(each): return each[0]=="pipe_clip" and each[1].is_equal_approx(ear.there.pipe.CLIP)),"The clip is not heard")
	_pass(1.)
	_be(YARD)
	ear.reset_timeline()
	_heard()
	_be(YARD,{"pipe_fixed":true})
	_pass(.1)
	check(not _heard().any(func(each): return each[0]=="pipe_clip"),"A save is loaded, and the clip snaps")
	_again(YARD,{"pipe_fixed":true})
	_says(12.,"t_none_0","radio")
	var usual: float = _all("his")[0][3]
	said.clear()
	_says(3.,"t_yard_pipe_0","radio")
	knocks.clear()
	now = 0.
	_pass(5.)
	check(_all("real").is_empty() and _all("his").size()==3,"He thanks her and it does not go on knocking: %s" % [knocks])
	for row in _all("his"): check(is_equal_approx(row[3],2.*usual),"It is not 6 dB louder than behind his voice: %.3f and %.3f" % [row[3],usual])
	check(said==["[ Behind him, a pipe knocks. ]"],"In print: %s" % [said])
	check(ear._duck<.5,"The rain comes back before it has been heard")
	# What he says next has the usual one behind it.
	knocks.clear()
	_says(20.,"t_yard_keys_0","radio")
	check(not _all("his").is_empty() and is_equal_approx(_all("his")[0][3],usual) and _all("his").all(func(row): return row[3]<1.01*usual),"It stays loud: %s" % [knocks])

# Beside her in the call box, and along the wall in the end. --------------------

func _call_box() -> void:
	# Out there the real one is where she has to look for it.
	_again(YARD)
	_pass(40.)
	check(_all("real").size()>1 and _all("real").all(func(row): return row[2].is_equal_approx(ear.there.pipe.CLIP)),"The loose pipe knocks on the wrong side of the house")
	ear.there.mouth("pipe",Vector3(2.,1.,9.))
	knocks.clear()
	_pass(40.)
	check(_all("real").size()>1 and _all("real")[0][2].is_equal_approx(Vector3(2.,1.,9.)),"The yard cannot say where the pipe hangs")
	ear.there.hush()
	_again(YARD,{"box":"lifted"})
	camera.position = Vector3(-8.15,1.55,1.9)
	_says(40.,"t_none_0","phone")
	var beside := _all("beside")
	check(beside.size()>4 and _all("his").is_empty(),"In the call box it does not knock beside her")
	for row in beside: check(row[2].distance_to(camera.position)<1. and row[2].is_equal_approx(beside[0][2]),"The knock in the call box wanders")
	knocks.clear()
	_be(YARD,{"box":""})
	_pass(30.)
	check(_all("his").is_empty() and _all("beside").is_empty(),"She has hung up in the call box and it knocks on: %s" % [knocks])
	_be(YARD,{"box":"lifted"})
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
	# Nobody has said where the pipe runs. It still leads to the cord. A run that is on its way
	# now and then still has knocks of the old path to come.
	while not ear.there.pipe._run.is_empty(): _pass(.1)
	ear.there.pipe.along(PackedVector3Array())
	knocks.clear()
	_pass(60.)
	wall = _all("wall")
	check(wall.size()>=9 and wall[0][2].distance_to(ear.there.CLOCKS[0])<.3 and wall.any(func(row): return row[2].distance_to(Vector3(.85,1.4,5.2))<.2),"Without a path it does not run to the cord: %s" % [wall.map(func(row): return row[2])])
	_again(HOME,{"pipe_fixed":true})
	ear.fx("pipe")
	_pass(60.)
	check(_all("wall").is_empty(),"It runs along the wall before the end")

## Whatever he is heard through, the pipe comes out of the same thing.
func _same_line() -> void:
	# What she says herself comes out of no loudspeaker, and he stays on the line behind it.
	_again(HOME)
	ear.voice("t_intro_cider_0","You","speaker")
	check(ear._speech==ear._handset and ear._handset.bus==StringName(ear._buses.speech) and is_equal_approx(ear._handset.volume_linear,1.) and ear._carrier==0.,"Her own voice comes out of the telephone")
	ear.stop_voice()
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
			if ear.there.ABOUT.has(row.cue) or ear.there.THINGS.has(row.cue):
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

## The telephone in the yard is heard at the desk, through the south door.
func _booth() -> void:
	var there: Node = ear.there
	var bells := func() -> Array: return there._bells.filter(func(each): return is_instance_valid(each) and not each.is_queued_for_deletion())
	_again(HOME)
	_pass(20.)
	check(bells.call().is_empty(),"The booth rings before the story says so")
	_heard()
	said.clear()
	_be(HOME,{"box":"ringing"})
	_pass(.4)
	var both: Array = bells.call()
	check(both.size()==2 and both[0].position.is_equal_approx(there.BOOTH) and both[1].position.is_equal_approx(there.SOUTH),"The booth does not ring: %s" % [both])
	check(both[0].volume_linear<.01 and both[1].volume_linear>.9*there.BELLS[1][1],"Behind the shut door the bell is clear")
	check(said==["[ A telephone rings outside. ]"],"Nobody can read that it rings: %s" % [said])
	_pass(18.)
	check(_heard().filter(func(each): return each[0]=="booth_ring_door").size()==4,"It does not ring every six seconds")
	# She opens the door in the middle of it.
	_again(HOME)
	_be(HOME,{"box":"ringing"})
	_pass(.5)
	ear.travel("station>yard")
	_be(YARD,{"box":"ringing"})
	_pass(.5)
	check(there._open<.01,"The door is open before the bolt has been turned")
	_pass(1.2)
	both = bells.call()
	check(both[0].volume_linear>.9*there.BELLS[0][1] and both[1].volume_linear<.05,"The door is open and the bell stays behind it")
	# He speaks, and it leaves him room.
	ear.voice(SPOKEN,"Voice","radio")
	_pass(1.)
	check(both[0].volume_linear<.5*there.BELLS[0][1],"The bell covers him")
	ear.stop_voice()
	_pass(5.)
	# The yard knows better where the booth stands, and may ring it itself.
	there.mouth("booth",Vector3(4.,1.,9.))
	_pass(6.)
	check(bells.call()[0].position.is_equal_approx(Vector3(4.,1.,9.)),"The booth does not stand where the yard says")
	there.booth(false)
	_pass(7.)
	check(bells.call().is_empty(),"The yard rings it itself, and it rings twice")
	there.hush()
	_pass(1.)
	check(not bells.call().is_empty(),"The next time nobody rings it")
	# Lifted: over, but not within a sample.
	_be(YARD,{"box":"lifted"})
	_pass(STEP)
	check(not bells.call().is_empty(),"The bell is cut off")
	_pass(.4)
	check(bells.call().is_empty(),"She has lifted it and it rings on")
	# Two kilometres away nobody hears it.
	_be(RIDE,{"box":"ringing"})
	_pass(8.)
	check(bells.call().is_empty(),"The booth is heard in the truck")
	_be(HOME)
	_pass(1.)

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
