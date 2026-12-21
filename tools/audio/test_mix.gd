extends SceneTree
## Real-time output test. It measures mixer samples, without relying on a microphone.
## godot --headless --path game --script ../tools/audio/test_mix.gd

const Mixer = preload("res://sound/sound.gd")
var failed := 0
var analyser := AudioEffectCapture.new()
var mixer = Mixer.new()
var peak := 0.0

func check(condition: bool, what: String) -> void:
	if not condition:
		push_error(what)
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func samples(seconds: float) -> PackedVector2Array:
	analyser.clear_buffer()
	var count := int(AudioServer.get_mix_rate() * seconds)
	var deadline := Time.get_ticks_msec() + int(seconds * 3000 + 2500)
	while analyser.get_frames_available() < count:
		if Time.get_ticks_msec() > deadline:
			check(false, "Mixer did not advance")
			break
		await process_frame
	return analyser.get_buffer(mini(analyser.get_frames_available(), count))

func rms(label: String, frames: PackedVector2Array) -> Vector2:
	var energy := Vector2.ZERO
	for sample in frames:
		energy += sample * sample
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	var average := energy / maxi(frames.size(), 1)
	var value := Vector2(sqrt(average.x), sqrt(average.y))
	print("%-16s   L %6.1f dB   R %6.1f dB" % [label, linear_to_db(value.x), linear_to_db(value.y)])
	return value

func component(frames: PackedVector2Array, hz: float) -> float:
	var sum := Vector2.ZERO
	var angle := TAU * hz / AudioServer.get_mix_rate()
	for i in frames.size():
		sum += Vector2.from_angle(i * angle) * frames[i].x
	return sum.length() / maxi(frames.size(), 1)

func line_room(camera: Camera3D) -> void:
	var state := {"time":12., "campaign":true, "chapter":1, "power":true, "rain":1.,
		"patch":[1,2,3,4,5,6], "context":{"water":7.8}}
	camera.position = Vector3(3.6, 1.51, 6.01)
	mixer.sync(state)
	mixer.levels(1., 0., 1.)
	await create_timer(.46).timeout
	mixer.fx("patch_in")
	var right := rms("Patch at right", await samples(.48))
	check(right.y > .018 and right.y > right.x*1.15, "Patch socket location lost")
	mixer.fx("gate")
	var left := rms("Gate at left", await samples(.68))
	check(left.x > .016 and left.x > left.y*1.1, "Selector location lost")
	state.ringing = "red"
	mixer.sync(state)
	await create_timer(.24).timeout
	var bell := rms("Bell from rack", await samples(.66))
	check(bell.length() > .016, "Phone inaudible from the switchboard")
	state.ringing = ""
	state.power = false
	mixer.sync(state)
	mixer.levels(1., 1., 1.)
	await create_timer(1.).timeout
	var cells := rms("Battery room", await samples(.69))
	check(cells.length() > .024, "Line room went dead on battery")
	check(bell.length() > cells.length()*1.36, "Bell too close to the battery room noise floor")
	state.chapter = 6
	state.ending_id = "chorus"
	mixer.sync(state)
	await create_timer(2.1).timeout
	check(mixer._score._score.playing, "Closing theme did not start")
	rms("Closing theme", await samples(.78))
	mixer.voice("c6_end_chorus_0")
	await create_timer(.32).timeout
	var closing := rms("Closing call", await samples(.88))
	check(closing.length() > .054 and mixer._score._score.volume_linear < .10, "Closing voice masked")
	mixer.stop_voice()
	mixer.fx("silence")
	await create_timer(.55).timeout
	var silence := rms("Cue suppression", await samples(.49))
	check(silence.length() < .001, "Closing song continued during dead air")

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1.5, 1.24)
	camera.current = true
	root.add_child(mixer)
	analyser.buffer_length = 2.5
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, analyser)
	mixer.levels(1.0, 1.0, 1.0)
	mixer.sync({"power":true, "rain":1.0})
	await create_timer(0.32).timeout
	var room := rms("Room", await samples(.65))
	check(room.x > .005 and room.y > .005, "Missing room bed")
	mixer.levels(1.0, 0.0, 1.0)
	mixer.sync({"ringing":"red"})
	await create_timer(.19).timeout
	var red := rms("Red phone", await samples(.74))
	check(red.y > .02 and red.y > red.x * 1.04, "Red phone must be audible on the right")
	mixer.sync({"ringing":"beige"})
	await create_timer(.19).timeout
	var beige := rms("Beige phone", await samples(.74))
	check(beige.x > .02 and beige.x > beige.y * 1.04, "Beige phone must be audible on the left")
	mixer.sync({"receiver":"beige"})
	mixer.fx("dial")
	await create_timer(1.15).timeout
	var tone := await samples(.33)
	rms("Dial tone", tone)
	check(component(tone, 350) > .004 and component(tone, 440) > .004, "Lost dial-tone frequency")
	mixer.fx("dial_2")
	var button := await samples(.24)
	rms("Button 2", button)
	check(component(button, 697) > .003 and component(button, 1336) > .003, "Incorrect DTMF pair")
	mixer.sync({})
	mixer.voice("handover_0")
	await create_timer(.25).timeout
	var tape := rms("Tape", await samples(.67))
	check(tape.x > .04 and tape.y > .04, "No voice output")
	paused = true
	await create_timer(.4).timeout
	var during := rms("Paused", await samples(.24))
	check(during.length() < .003, "Sound continued during pause")
	paused = false
	await create_timer(.11).timeout
	var resumed := rms("Resumed", await samples(.66))
	check(resumed.length() > .02, "Sound did not resume")
	mixer.levels(1.0, 1.0, 1.0)
	mixer.sync({"receiver":"red", "rain":1.0, "horror":4, "time":2474.0})
	var warning := mixer.voice("self_0")
	var slowed := "--slow-warning" in OS.get_cmdline_user_args()
	if slowed: mixer._speech.pitch_scale = .62
	await create_timer(.19).timeout
	var whisper := rms("Dispatch", await samples(.94))
	check(whisper.length() > .04, "Last warning inaudible")
	# The game counts three seconds from the last word, even if the audio
	# device has run slowly. A timer can start this measurement mid-sentence.
	var limit := Time.get_ticks_msec() + int(warning*4000)
	while mixer._speech.playing and Time.get_ticks_msec()<limit:
		await process_frame
	check(not mixer._speech.playing, "Warning never finished")
	check(mixer._silence>=3., "A delayed last word shortened the silence before the knock")
	print("Warning ended with %.3f s of room suppression" % mixer._silence)
	if slowed: mixer._speech.pitch_scale = 1.
	# Allow the handset filter to decay before checking the room bed.
	await samples(.25)
	var silence := rms("Before knock", await samples(1.20))
	check(silence.length() < .001, "Room must fall silent before the knock")
	mixer.fx("knock")
	var door := rms("Three knocks", await samples(1.36))
	check(door.length() > .025, "Door inaudible")
	if "--campaign" in OS.get_cmdline_user_args():
		await line_room(camera)
	check(peak < .98, "Output clipped")
	await mixer.drain()
	AudioServer.remove_bus_effect(0, slot)
	mixer.queue_free()
	await process_frame
	print("MIX QA  peak %.1f dBFS / %d failures" % [linear_to_db(peak), failed])
	quit(1 if failed else 0)
