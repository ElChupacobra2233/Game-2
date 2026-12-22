extends SceneTree
## In-engine speech, captions and source changes at the door. No microphone.
## From game/ run godot --headless --script ../tools/audio/test_encounter.gd

const Mixer = preload("res://sound/sound.gd")
const Dialogue = preload("res://dialogue.gd")
const SEQUENCE := [
	{"id":"lamp","at":12.0}, {"id":"page_down","at":12.42}, {"id":"cassette","at":13.11}]
const CHAIR := Vector3(-.732,.43,1.671)
var failures := 0
var mix := Mixer.new()
var feed := Dialogue.new()
var camera := Camera3D.new()
var analyser := AudioEffectCapture.new()
var rails: Array = []
var room_text: Array = []
var captions: Array = []
var heard: Array = []
var posted: Array = []
var rate: float
var sheet: Dictionary

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failures += 1

func caption(who: String, words: String, size: int) -> void:
	captions.append([who, words, size])

func send(id: String) -> void:
	var k := id.rfind("_")
	var cue: Dictionary = sheet[id.left(k)][int(id.substr(k+1))]
	feed.enqueue(id, cue.speaker, cue.text)

func capture(seconds: float) -> PackedVector2Array:
	analyser.clear_buffer()
	var count := roundi(rate * seconds)
	var end := Time.get_ticks_msec() + roundi(4000 + 3000*seconds)
	while analyser.get_frames_available() < count and Time.get_ticks_msec() < end:
		await process_frame
	check(analyser.get_frames_available() >= count, "Audio server did not advance")
	return analyser.get_buffer(mini(count, analyser.get_frames_available()))

func section(name: String, frames: PackedVector2Array, t0: float, t1: float) -> Vector2:
	var chunk := frames.slice(roundi(t0*rate), roundi(t1*rate))
	var energy := Vector2.ZERO
	var mono := 0.
	var peak := 0.
	for frame in chunk:
		energy += frame*frame
		mono += pow((frame.x+frame.y)*.5, 2.)
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var levels := Vector2(sqrt(energy.x),sqrt(energy.y)) / sqrt(maxi(1,chunk.size()))
	check(peak < .98 and mono > .24*(energy.x+energy.y), name+" clipped or lost in mono")
	print("%-16s L %6.1f dB  R %6.1f dB  Mono %6.1f dB" % [
		name, linear_to_db(levels.x), linear_to_db(levels.y), linear_to_db(sqrt(mono/maxi(1,chunk.size())))])
	return levels

func room() -> void:
	var locations := {"ceiling":Mixer.OVERHEAD, "bearing":Mixer.FAN, "bleed":Mixer.RADIO,
		"siren":Mixer.ROAD, "downspout":Mixer.GUTTER}
	check(mix._tracks.roof is AudioStreamPlayer3D and mix._tracks.roof.position == Mixer.ROOF, "Roof lost its height")
	mix.sync({"time":960., "rain":.87})
	var last := -100.
	var finish := -1.
	var first := {}
	var starts := 0
	for i in 560:
		var at := i*.5
		if finish > 0. and at >= finish:
			mix._stop_detail()
			finish = -1.
		mix._process(.5)
		if finish < 0. and is_instance_valid(mix._detail):
			var name := str(mix._detail.get_meta("transient"))
			check(at-last >= 13., "Two ambient details overlapped")
			check(locations[name] == mix._detail.position and mix._detail.bus == mix._buses.weather, "Misplaced " + name)
			check(mix._detail.volume_linear < .31, "Loud " + name)
			if not first.has(name):
				first[name] = at
				check(room_text[-1] == Mixer.DETAIL_TEXT[name], "Missing caption for " + name)
			if name=="bearing":
				check(absf(sin(mix._swing)) >= .84, "Bearing off the turn")
			last = at
			finish = last+mix._detail.stream.get_length()/mix._detail.pitch_scale
			starts += 1
	check(first.size()==locations.size() and starts <= 14, "Room too empty or too busy")
	check(rails.is_empty() and not mix._score._score.playing, "Generated an action or a sting")
	print("Ordinary work    %d sounds in 280 s, first heard %s" % [starts,first])
	mix.sync({"time":959.})
	mix._detail_at["bleed"] = 0.
	mix._ordinary_room(.01)
	check(mix._detail and mix._detail.position==Mixer.RADIO, "Radio bleed missing")
	mix.sync({"time":959., "power":false})
	check(not is_instance_valid(mix._detail) and not mix._available("bearing"), "Dead equipment made noise")
	mix.sync({"time":959., "fan":false})
	check(not mix._available("bearing") and mix._available("bleed"), "Fan switch also killed the radio")
	for state in [{"director_memory":{"hold":19.}}, {"audio_quiet":true}, {"watching":false}, {"radio_playing":true},
			{"tape_playing":true}, {"horror":4}, {"ringing":"red"}, {"receiver":"beige"}, {"silent":true}]:
		mix.sync(state)
		var times := mix._detail_at.duplicate()
		mix._ordinary_room(61.)
		check(times == mix._detail_at and not is_instance_valid(mix._detail), "Detail during " + str(state))
	mix.sync({"time":958., "director_memory":{"hold":20.}})
	mix._process(1.)
	check(mix._duck > .96, "A long reservation flattened the ordinary sound")
	mix.sync({"time":959., "audio_quiet":true})
	mix._process(.75)
	check(mix._duck>.3 and mix._duck<.4 and mix._tracks.fan.volume_linear<.024, "No local quiet before a reveal")
	mix.sync({"time":959.})
	mix._detail_at["ceiling"] = 0.
	mix._ordinary_room(2.)
	check(not is_instance_valid(mix._detail), "Deferred event released on first free frame")
	mix._ordinary_room(3.)
	check(mix._detail and mix._detail.position == Mixer.OVERHEAD, "No return after rest")
	mix.voice("window_warning_0")
	check(not is_instance_valid(mix._detail), "The warning competed with a scrape")
	mix.stop_voice()
	mix.fx("siren")
	check(mix.play_memory(SEQUENCE, false) and not is_instance_valid(mix._detail), "Siren masked the return")
	mix.sync({"time":0.})
	check(mix._detail_at == Mixer.FIRST_DETAIL and not mix.memory_playing(), "Clock restore retained old room events")

func stirred() -> void:
	# After too much quiet the next of the rarer noises comes at once.
	var due := {"downspout":900., "bearing":900., "bleed":700., "siren":650., "ceiling":800.}
	mix.sync({"time":959., "rain":.87})
	for row in [["siren",Mixer.ROAD,{}],["bleed",Mixer.RADIO,{"horror":3}],["ceiling",Mixer.OVERHEAD,{"horror":3,"power":false}]]:
		mix._stop_detail()
		mix.sync({"time":959., "rain":.87}.merged(row[2]))
		mix._detail_at = due.duplicate()
		mix._detail_rest = 19.
		var before := room_text.size()
		mix.stir()
		mix._ordinary_room(2.)
		check(not is_instance_valid(mix._detail), "No room between the gutter and the "+row[0])
		mix._ordinary_room(1.)
		check(mix._detail and mix._detail.position == row[1], "Not the next noise that can be made, but "+str(mix._detail))
		check(room_text.size() == before+1 and room_text[-1] == Mixer.DETAIL_TEXT[row[0]], "Stirred without a caption")
		check(due.keys().all(func(id): return id == row[0] or mix._detail_at[id] > 600.), "More than one noise at a time")
	# It is no way around anything that keeps the room still.
	for state in [{"audio_quiet":true}, {"horror":4}, {"ringing":"red"}, {"receiver":"beige"}, {"silent":true}]:
		mix._stop_detail()
		mix.sync(state)
		mix._detail_at = due.duplicate()
		mix.stir()
		mix._ordinary_room(30.)
		check(not is_instance_valid(mix._detail), "Stirred during " + str(state))
	mix.sync({"time":0.})

func leak() -> void:
	var splashes: Array = []
	var contact := func(): splashes.append(true)
	mix.leak_impact.connect(contact)
	mix.sync({"time":1., "rain":.94})
	check(mix._tracks.side.stream != mix._tracks.pane.stream, "Two panes share one rain recording")
	check(mix._tracks.side.stream.loop and mix._tracks.pane.stream.loop, "Rain stopped at a loop")
	mix.fx("siren")
	mix._drip_at = .1
	mix._ordinary_room(.25)
	check(splashes.is_empty(), "Leak competed with the siren")
	mix._stop_detail()
	mix._ordinary_room(.25)
	check(splashes.size() == 1, "Missing first ripple after the siren")
	var last = mix.get_child(-1).stream
	for i in 8:
		mix.fx("drip")
		var player := mix.get_child(-1) as AudioStreamPlayer3D
		check(player != null and player.position == Mixer.BUCKET, "Drop missed the water")
		check(player.stream != last and player.pitch_scale == 1., "Repeated or mistimed splash")
		check(player.bus == mix._buses.weather and player.volume_linear < .25, "Loud leak")
		last = player.stream
	check(splashes.size() == 9 and rails.is_empty(), "Leak created an action or lost its ripple")
	mix.leak_impact.disconnect(contact)
	mix.reset_timeline()

func restore() -> void:
	for stamp in [601., 943.]:
		mix.sync({"time":601., "receiver":"beige"})
		mix.fx("dial")
		mix.fx("knock")
		mix.voice("handover_0")
		mix.fx("silence")
		mix.reset_timeline()
		mix.sync({"time":stamp})
		var stale := false
		for p in mix.get_children():
			if p.has_meta("transient") and not p.is_queued_for_deletion():
				stale = true
		check(not stale and mix._silence==0. and mix._spooling==0., "Stale effect after restore at "+str(stamp))
		check(not mix._dialtone.playing and not mix._speech.playing, "Audio carried through a restore")
		check(mix._tracks.roof.playing and mix._tracks.fan.playing, "Restoring stopped the weather")
	mix.sync({"time":0.})

func thunder() -> void:
	var bearing := Vector3(-9.,5.41,-8.58)
	mix.thunder_at(bearing)
	var storm := mix._rumble
	check(storm.position==bearing and storm.volume_linear>.6, "Lost storm direction or level")
	mix.voice("bus_river_0")
	mix._process(.37)
	check(storm.volume_linear<.18, "Earlier thunder masked a call")
	mix.stop_voice()
	mix._process(.16)
	check(mix._duck < .57 and storm.volume_linear<.18, "The storm surged between phrases")
	mix.voice("cal_aftermath_1")
	mix.thunder_at(-bearing)
	storm = mix._rumble
	check(storm.volume_linear < .18 and storm.position == -bearing, "Storm drowned a quiet clue")
	mix.stop_voice()
	mix._process(.41)
	check(mix.play_memory(SEQUENCE,false), "Missing return in rain")
	mix._process(.28)
	mix.thunder_at(bearing)
	check(mix._rumble == storm and storm.volume_linear < .05, "Thunder drowned a gesture")
	mix.stop_memory()
	mix.voice("behind_0")
	mix.thunder_at(bearing)
	check(mix._rumble == storm, "Thunder over the visitor")
	mix.reset_timeline()
	mix.sync({"time":0.})

func cancellation() -> void:
	feed.speaker_name = func(label): return "Return line" if label == "Operator" else label
	send("exchange_0")
	feed.tick(.2)
	check(captions[-1][0] == "" and captions[-1][1]==sheet.exchange[0].text, "Lost open circuit")
	feed.clear()
	send("exchange_1")
	feed.tick(.2)
	check(captions[-1][0] == "Return line" and feed.current.speaker == "Operator", "Premature identity")
	feed.clear()
	send("window_warning_0")
	feed.tick(.2)
	check(captions[-1][1] == sheet.window_warning[0].text, "Wrong open line")
	send("bus_river_0")
	feed.tick(.2)
	send("window_warning_0")
	check(feed.current.id=="bus_river_0" and feed.queue.is_empty(), "A warning delayed emergency traffic")
	feed.clear()
	send("behind_0")
	feed.tick(.2)
	check(captions[-1][1]=="Give me the book." and feed.remaining>4., "Second phrase revealed early")
	feed.tick(1.75)
	check(captions[-1][1].contains("creaks"), "Missing chair caption")
	var restored := feed.dump()
	feed.clear()
	check(mix.visitor_elapsed()<0., "Door voice survived clear")
	feed.queue=restored
	feed.tick(.2)
	check(feed.remaining>4. and posted.count("behind_0")==1, "Restored speech skipped or logged twice")
	feed.tick(2.55)
	check(captions[-1][1]=="You can go home." and captions[-1][0].contains("desk"), "Lost chair phrase")
	feed.skip()
	check(heard.count("behind_0")==1 and mix.visitor_elapsed()<0., "Skip left a voice on the chair")
	feed.prefs.subtitles=false
	send("behind_0")
	feed.tick(.2)
	check(captions[-1][1].is_empty(), "Speech subtitles visible when disabled")
	feed.tick(1.8)
	check(captions[-1][1].contains("desk"), "Chair location lost with dialogue off")
	feed.prefs.subtitles=true
	feed.clear()

func passenger() -> void:
	for enabled in [true, false]:
		feed.prefs.subtitles = enabled
		for id in ["bus_river_3", "cal_aftermath_1"]:
			send(id)
			feed.tick(.2)
			var first: String = captions[-1][1]
			check((not first.is_empty()) == enabled, "Call ignored dialogue preference")
			feed.tick(feed.remaining - 1.84)
			check(captions[-1][1]==first, "Latch revealed before Cal finished")
			feed.tick(.13)
			check(captions[-1][0]=="" and captions[-1][1]=="[Metal scrapes. Two clicks.]", "Missing latch")
			feed.clear()
			check(captions[-1][1].is_empty(), "Latch caption survived a hangup")
	feed.prefs.subtitles = true

func echo() -> void:
	for id in Mixer.SIGNATURES:
		mix.fx(id)
	check(rails == Mixer.SIGNATURES, "A real equipment sound was missed or recorded twice")
	mix.voice("handover_0")
	check(mix._spooling > 0., "Tape failed to start")
	mix.stop_voice()
	mix.fx("cassette_stop")
	check(mix._spooling==0. and rails==Mixer.SIGNATURES, "Stop entered memory or left a running tape")
	var stop = mix.get_child(-1)
	check(stop.position == Mixer.TAPE and stop.stream == mix._field("cassette_stop"), "Wrong tape stop")
	check(not mix.play_memory([{"id":"lamp","at":0.},{"id":"cassette_stop","at":.4}],true), "Return pressed stop")
	mix.sync({"time":3.})
	mix.sync({"time":1.})
	check(not mix.play_memory([],true), "Echo without a source")
	check(not mix.play_memory([{"id":"dial_2","at":0.},{"id":"lamp","at":1.}],true), "Echo recorded a digit")
	check(not mix.play_memory([{"id":"rise","at":0.},{"id":"lamp","at":INF}],true), "Malformed echo played")
	check(mix.play_memory(SEQUENCE,true), "Desk echo failed")
	check(mix._recall_players[0].position.is_equal_approx(CHAIR), "Wrong chair")
	mix._memory_tick(.41)
	check(mix._recall.size()==2, "Sequence played early")
	mix._memory_tick(.02)
	check(mix._recall.size()==1, "Page lost its interval")
	mix._memory_tick(.69)
	check(mix._recall.is_empty() and mix._recall_players.size()==3, "Cassette missed its interval")
	check(rails==Mixer.SIGNATURES and not mix._dialtone.playing, "Return operated real equipment")
	mix.stop_memory()
	check(mix.play_memory(SEQUENCE,false), "Exterior echo failed")
	check(mix._recall_players[0].position.z>Mixer.DOOR.z, "Return inside a locked door")
	mix.sync({"ringing":"red"})
	check(mix._recall.is_empty() and not mix.play_memory(SEQUENCE,true), "Echo competes with a call")
	mix.sync({"time":8.})
	mix.play_memory(SEQUENCE,true)
	mix.voice("window_warning_0")
	check(mix._recall.is_empty() and not mix.play_memory(SEQUENCE,true), "Echo competes with a voice")
	mix.stop_voice()
	mix.play_memory(SEQUENCE,false)
	mix.sync({"time":7.})
	check(mix._recall.is_empty() and mix._recall_players.is_empty(), "Echo carried through a restore")

func run() -> void:
	sheet=JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json"))
	root.add_child(camera)
	camera.position=Vector3(.04,1.51,6.7)
	camera.rotation.y=-PI/2
	camera.current=true
	root.add_child(mix)
	mix.signature_used.connect(func(id): rails.append(id))
	mix.sound_caption.connect(func(words): room_text.append(words))
	feed.hud=self
	feed.prefs={"subtitles":true,"caption_size":23}
	feed.sound=mix
	feed.heard.connect(func(id): heard.append(id))
	feed.started.connect(func(id,_who,_words): posted.append(id))
	mix.sync({"time":0.,"operator_chair":CHAIR})
	room()
	stirred()
	leak()
	restore()
	thunder()
	cancellation()
	passenger()
	echo()
	rate=AudioServer.get_mix_rate()
	analyser.buffer_length=6.
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, analyser)
	mix.levels(1.,0.,1.,1.)
	await create_timer(.45).timeout
	mix.voice("behind_0")
	var frames := await capture(4.28)
	var door := section("Door",frames,.30,1.20)
	var turn := section("Creak",frames,1.76,2.23)
	var desk := section("Desk",frames,2.62,3.66)
	check(door.y > 1.4*door.x and door.y>.025, "Door did not speak at the right")
	check(turn.x > 1.2*turn.y and turn.x>.007, "Chair creak lost")
	check(desk.x > 1.4*desk.y and desk.x > door.y, "Second phrase failed to move to the chair")
	check(mix.visitor_elapsed()<0., "Stale performer")
	mix.stop_voice()
	mix.play_memory(SEQUENCE,false)
	var exterior := await capture(1.64)
	var outside := section("Outside",exterior,.0,1.49)
	check(outside.y > 1.4*outside.x, "Exterior sounds crossed the door")
	mix.play_memory(SEQUENCE,true)
	var interior := await capture(1.64)
	var inside := section("Inside",interior,.0,1.49)
	check(inside.x > 1.4*inside.y, "Second desk not at chair")
	await mix.drain()
	AudioServer.remove_bus_effect(0,slot)
	mix.queue_free()
	await process_frame
	print("ENCOUNTER QA  %d failures" % failures)
	quit(1 if failures else 0)
