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

func cancellation() -> void:
	feed.speaker_name = func(label): return "Return line" if label == "Operator" else label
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
	feed.hud=self
	feed.prefs={"subtitles":true,"caption_size":23}
	feed.sound=mix
	feed.heard.connect(func(id): heard.append(id))
	feed.started.connect(func(id,_who,_words): posted.append(id))
	mix.sync({"time":0.,"operator_chair":CHAIR})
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
