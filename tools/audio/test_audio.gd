extends SceneTree
## Run from repo root after import.
## godot --headless --path game --script ../tools/audio/test_audio.gd

const Mixer = preload("res://sound/sound.gd")
const Dialogue = preload("res://dialogue.gd")
const Plate = preload("res://world/entry_contact.gd")
var failed := 0
var captions := []

func caption(who: String, body: String, size: int) -> void:
	captions.append([who, body, size])

func check(condition: bool, what: String) -> void:
	if not condition:
		push_error(what)
		failed += 1

# Check what the player sees against the recorded pencil strikes. A frame
# either side of each event should distinguish the sound from its caption.
const RETURNS := {"c4_ident_kitchen_0": ["Kitchen", .25], "c4_ident_stockyard_0": ["Stockyard", 1.15]}

func check_return(dialogue, id: String, caption_text: String) -> void:
	var room: String = RETURNS[id][0]
	var delay: float = RETURNS[id][1]
	var label := "[" + room + " • "
	var previous := label + "Tape running.]"
	check(captions[-1] == ["", previous, 24], "Return announced early " + id)
	var elapsed := 0.
	for event in [[.18, label + "Tap.]"], [.49, label + "Tap. Tap.]"], [.49 + delay, caption_text]]:
		var at: float = event[0]
		dialogue.tick(at - elapsed - .01)
		check(captions[-1] == ["", previous, 24], "Caption ahead of pencil " + id)
		dialogue.tick(.02)
		previous = event[1]
		check(captions[-1] == ["", previous, 24], "Late pencil or breath " + id)
		elapsed = at + .01
	var suffix := "%.2f s. Breath, sob, hummed note.]" % delay
	check(caption_text == label + "Two taps. " + suffix, "Transcript does not match door " + id)
	check(dialogue.remaining >= suffix.length()/18., "Reply too brief to read " + id)

func check_answer(dialogue, script, first: String, following: String, index: int, wait: float) -> void:
	var cue = script[first][0]
	var reply = script[following][index]
	dialogue.clear()
	dialogue.enqueue(first + "_0", cue.speaker, cue.text)
	dialogue.enqueue(following + "_" + str(index), reply.speaker, reply.text)
	dialogue.tick(.01)
	dialogue.tick(dialogue.remaining + .01)
	check(dialogue.current.is_empty() and dialogue.busy(), "Lost reply after " + first)
	dialogue.tick(wait - .01)
	check(dialogue.current.is_empty() and captions[-1][1].is_empty(), "No wait for " + following)
	dialogue.tick(.02)
	check(captions[-1] == [reply.speaker, reply.text, 24], "Late answer in " + following)
	dialogue.clear()

func _initialize() -> void:
	run.call_deferred()

func instruments(mixer) -> void:
	mixer.sync({"receiver":"beige"})
	mixer.fx("dial")
	mixer.fx("dial_key")
	check(mixer._dialtone.playing, "Unaccepted CALL silenced dial tone")
	var count: int = mixer.get_child_count()
	mixer.fx("click")
	check(mixer._dialtone.playing and mixer.get_child_count()==count, "DEL doubled or opened the circuit")
	for key in "6211":
		count = mixer.get_child_count()
		mixer.fx("dial_key")
		mixer.fx("dial_"+key)
		var cap = mixer.get_child(-2)
		var tone = mixer.get_child(-1)
		check(mixer.get_child_count()==count+2 and cap.playing and cap.position==Mixer.BEIGE, "Key contact count")
		check(not mixer._dialtone.playing and tone.playing and tone.stream==mixer._field("dial_"+key), "Missed digit "+key)
		check(tone.pitch_scale==1. and tone is AudioStreamPlayer, "Transposed or displaced DTMF")
	mixer.fx("dial_key")
	await process_frame
	mixer.fx("click")
	check(mixer.get_child(-1).stream==mixer._field("click"), "Rejected fifth digit swallowed a later UI click")
	mixer.fx("dial_8")
	check(mixer.get_child(-2).stream==mixer._field("dial_key"), "Flat keypad lost its contact")
	mixer.fx("hangup")
	mixer.sync({})
	mixer.fx("echo_6")
	var echo = mixer.get_child(-1)
	check(echo.position==Mixer.BEIGE and echo.pitch_scale==1. and echo.stream==mixer._field("dial_6"), "Return digit moved")
	mixer.fx("static")
	var radio = mixer.get_child(-1)
	check(radio.stream==mixer._field("static"), "Open circuit lost its noise")
	for i in 3:
		mixer._process(.34)
		mixer.fx("static")
		check(not radio.playing, "Overlapping flat radio changes")
		radio = mixer.get_child(-1)
		check(radio.stream.get_length()<.26, "Flat tuning returned to full static")
	mixer._process(1.)
	mixer.fx("static")
	radio = mixer.get_child(-1)
	check(radio.stream==mixer._field("static"), "Standalone static lost after tuning")
	for mechanical in ["radio_knob", "radio_preset", "radio_preset", "radio_knob"]:
		mixer.fx(mechanical)
		mixer.fx("static")
		var switch = mixer.get_child(-2)
		var lock = mixer.get_child(-1)
		check(switch.playing and switch.position==Mixer.RADIO_PANEL and switch.stream==mixer._field(mechanical), "Missing detent")
		check(not radio.playing and lock.playing and lock.stream!=radio.stream, "Repeated or overlapping tuning burst")
		check(lock.position==Mixer.RADIO and lock.stream.get_length()<.26, "Slow tuning lock")
		radio = lock
	mixer.fx("pickup","red")
	check(not radio.playing, "Static followed pickup")
	mixer.fx("static")
	radio = mixer.get_child(-1)
	mixer.voice("bus_river_1")
	check(not radio.playing and mixer._speech.playing, "Static across first word")
	mixer.fx("radio_knob")
	count = mixer.get_child_count()
	mixer.fx("static")
	check(mixer.get_child_count()==count and mixer._speech.playing, "Tuning obscured the call")
	mixer.reset_timeline()
	mixer.fx("cassette")
	var transport = mixer.get_child(-1)
	for lever in ["rewind", "rewind", "cassette_stop", "cassette"]:
		mixer.fx(lever)
		check(not transport.playing, "Previous transport ran through "+lever)
		transport = mixer.get_child(-1)
		check(transport.playing and transport.stream==mixer._field(lever), "Missed "+lever)
	mixer.voice("handover_0")
	check(transport.playing, "Handover swallowed its own play key")
	mixer.voice("bus_river_1")
	check(not transport.playing and mixer._speech.playing, "Transport ran into the emergency")
	mixer.reset_timeline()

func run() -> void:
	var initial := AudioServer.bus_count
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 1.5, 1.24)
	camera.current = true
	var mixer = Mixer.new()
	root.add_child(mixer)
	check(AudioServer.bus_count == initial + 5, "Mixer setup failed")
	var wire:int = mixer._index("wire")
	check(AudioServer.get_bus_send(wire)==mixer._buses.speech, "The wire follows the volume of the voices")
	check(AudioServer.get_bus_effect(wire,0).cutoff_hz==320. and AudioServer.get_bus_effect(wire,1).cutoff_hz==2900., "A telephone hears no bass and no treble")
	check(mixer._tracks.size() == 11, "Missing ambience layers")
	mixer.levels(0.75, 0.5, 1.0)
	mixer.sync({"title":true})
	check(mixer._tracks.title.playing, "No menu music")
	mixer.sync({"ringing":"red"})
	await process_frame
	await process_frame
	check(is_instance_valid(mixer._ringer) and mixer._ringer.playing, "Silent red phone")
	check(mixer._ringer.position == Mixer.RED, "Bell emitted from wrong location")
	mixer.voice("handover_0")
	mixer._process(.14)
	check(mixer._ringer.volume_linear<.37,"Bell covered a tape")
	mixer.stop_voice()
	mixer._process(.28)
	check(mixer._ringer.volume_linear<.37,"Bell surged between phrases")
	mixer._process(.16)
	mixer._process(.055)
	check(mixer._ringer.volume_linear>.4 and mixer._ringer.volume_linear<.7,"Abrupt return of bell")
	mixer._process(.58)
	check(mixer._ringer.volume_linear>.8,"Bell still muffled after tape finished")
	mixer.sync({"receiver":"red", "ringing":"red"})
	check(mixer._ringer == null, "Bell continued after pickup")
	mixer.sync({"receiver":"", "ringing":"beige"})
	await process_frame
	check(is_instance_valid(mixer._ringer) and mixer._ringer.position == Mixer.BEIGE, "Beige ringer")
	mixer.sync({"receiver":"", "ringing":""})
	await instruments(mixer)
	mixer.sync({"time":1489.0})
	mixer.fx("silence")
	mixer.sync({"time":960.0})
	check(mixer._silence == 0, "Silence carried across retry")
	mixer.sync({"receiver":"red", "time":2469.0})
	var warning := mixer.voice("self_0")
	check(mixer._silence >= warning + 3.0, "Storm resumed before the knock")
	mixer.stop_voice()
	mixer.sync({"time":960.0})
	camera.position = Vector3(0, 1.5, 6.3)
	mixer.fx("step")
	check(mixer._variant.has("lino"), "Hall footstep on carpet")
	mixer._process(.75)
	check(mixer._hall > .9, "Missing hallway reflections")
	camera.position = Vector3(0, 1.5, 1.24)
	var script = JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json"))
	var codas = JSON.parse_string(FileAccess.get_file_as_string(Mixer.CODA_SCRIPT))
	check(codas is Dictionary and not codas.is_empty(), "Missing coda script")
	if codas is Dictionary:
		script.merge(codas)
	if "--campaign" in OS.get_cmdline_user_args():
		var more = JSON.parse_string(FileAccess.get_file_as_string(Mixer.CAMPAIGN_SCRIPT))
		check(more is Dictionary and not more.is_empty(), "Missing campaign script")
		if more is Dictionary:
			var only := OS.get_cmdline_user_args()
			only.remove_at(only.find("--campaign"))
			if only.is_empty():
				script.merge(more)
			else:
				for chapter in only:
					var before: int = script.size()
					for scene in more:
						if scene.begins_with(chapter + "_"):
							script[scene] = more[scene]
					check(script.size() > before, "No lines for chapter " + chapter)
				print("Campaign chapter filter ", only)
	check(Mixer.campaign_take("c3_gate_2") and not Mixer.campaign_take("cal_ridge_0"), "Voice bank routing")
	mixer.sync({"listener_position":Vector3(0,1.5,6.7)})
	check(mixer._listener().z > 6.6, "CCTV listener override ignored")
	mixer.sync({})
	var dialogue = Dialogue.new()
	dialogue.sound = mixer
	dialogue.hud = self
	dialogue.prefs = {"subtitles":true, "caption_size":24}
	var count := 0
	var total := 0.0
	for scene in script:
		for i in range(script[scene].size()):
			var line = script[scene][i]
			var id = scene + "_" + str(i)
			if not ResourceLoader.exists(Mixer.take_path(id)):
				check(false, "Missing recording " + id)
				continue
			var tape: bool = scene in ["handover", "archive"] or line.get("channel", "") == "tape"
			check(mixer.is_tape(id) == tape, "Incorrect tape routing " + id)
			dialogue.enqueue(id, line.speaker, line.text)
			# These are isolated takes. Test the longer live gaps below.
			dialogue.tick(2.0)
			var duration: float = dialogue.remaining
			var recording := mixer._speech.stream as AudioStreamOggVorbis
			if recording == null:
				check(false, "Could not load Vorbis recording " + id)
				dialogue.clear()
				continue
			check(recording.resource_path == Mixer.take_path(id), "Wrong recording " + id)
			check(mixer._speech.playing and not recording.loop, "Silent or looping take " + id)
			check(absf(recording.get_length() - duration) < .0001, "Bad duration " + id)
			var reading_time := maxf(1.72, line.text.length() / 18.0)
			check(duration + .001 >= reading_time, "Fast caption " + id)
			var expected := [line.speaker, line.text, 24]
			if id == "behind_0":
				expected = ["Through the door", "Give me the book.", 24]
			if id in RETURNS:
				check_return(dialogue, id, line.text)
			check(captions[-1] == expected, "Mismatched caption " + id)
			dialogue.tick(dialogue.remaining - .01)
			check(dialogue.busy() and mixer._speech.playing, "Premature stop " + id)
			dialogue.tick(.02)
			check(not dialogue.busy() and not mixer._speech.playing and captions[-1][1] == "", "Stale take " + id)
			total += duration
			count += 1
	if script.has("c6_end_long_book"):
		check_answer(dialogue, script, "c6_end_long_book", "c6_readback", 0, .65)
		check_answer(dialogue, script, "c6_end_long_book", "c6_end_unattended", 0, 1.85)
		check_answer(dialogue, script, "c6_end_unattended", "c6_end_unattended", 1, 1.10)
	# Clear the short inter-phrase carrier before trying every idle effect.
	mixer.reset_timeline()
	for effect in ["switch", "click", "step", "wet_step", "pickup", "hangup", "paper", "drawer", "locked",
		"key", "buzz", "static", "radio_knob", "radio_preset", "beep", "disconnect", "drip", "downspout", "siren", "creak", "breath", "thunder", "knock"]:
		var n := mixer.get_child_count()
		mixer.fx(effect)
		check(mixer.get_child_count() == n + 1, "No emitter " + effect)
	for digit in range(10):
		check(mixer._field("dial_" + str(digit)) != null, "Missing DTMF")
	for id in ["rise","sit","turn","page_down","teletype","punch","slip","snip",
			"lamp_relay","lamp_glass","strike_1","strike_2","strike_3","reply_1","reply_2","reply_3"]:
		mixer.fx(id)
		var source = mixer.get_child(-1)
		check(source.playing and source.stream == mixer._field(id), "Wrong station sound "+id)
		if id.begins_with("strike_"):
			check(source.position.is_equal_approx(Plate.CENTER), "Tap heard away from the contact plate")
		if id == "turn":
			var chair := source as AudioStreamPlayer3D
			var spindle := Vector3(-2.055,.43,2.626)
			var seat := Vector3(0,1.015,1.085)
			check(chair != null and chair.position.is_equal_approx(spindle), "Empty chair swivel misplaced")
			check(chair != null and chair.unit_size >= seat.distance_to(spindle), "Swivel lost under rain at desk")
	var previous := ""
	var strokes := {}
	for i in 27:
		mixer.fx("graphite")
		var nib = mixer.get_child(-1)
		var key: String = nib.stream.resource_path.get_file()
		check(nib.playing and key in ["graphite_1.ogg","graphite_2.ogg","graphite_3.ogg"], "Missing graphite stroke")
		check(key!=previous and nib.stream.get_length()/nib.pitch_scale<=.125, "Repeating or overlapping graphite")
		previous = key
		strokes[key] = true
	check(strokes.size()==3,"Not all graphite strokes reached the pad")
	mixer.sync({"field_view":true})
	strokes.clear()
	var pencil: AudioStreamPlayer3D
	for i in 27:
		mixer.fx("wax")
		if pencil:
			check(not pencil.playing,"Two pencils drawing at once")
		pencil = mixer.get_child(-1)
		var key: String = pencil.stream.resource_path.get_file()
		check(key in ["wax_1.ogg","wax_2.ogg","wax_3.ogg"] and key!=previous,"Repeated wax texture")
		check(pencil.playing and pencil.position==Mixer.SURVEY,"Pencil misplaced")
		check(absf(pencil.stream.get_length()/pencil.pitch_scale-.50)<.001,"Stroke out of sync")
		previous = key
		strokes[key] = true
	check(strokes.size()==3,"Missing survey pencil variants")
	mixer.sync({"field_view":true})
	check(pencil.playing,"Mark interrupted with survey open")
	mixer.fx("bus_pin")
	var bus = mixer.get_child(-1)
	check(bus.playing and bus.stream==mixer._field("bus_pin") and bus.position==Mixer.SURVEY,"Model bus misplaced")
	check(not pencil.playing,"Pencil held under bus")
	mixer.fx("wax")
	pencil = mixer.get_child(-1)
	mixer.sync({"field_view":false})
	check(not pencil.playing,"Pencil kept writing on closed map")
	if "--campaign" in OS.get_cmdline_user_args():
		for id in ["brass_drop","brass_pair"]:
			mixer.fx(id)
			var drawer = mixer.get_child(-1)
			check(drawer.position == Mixer.DRAWER and drawer.stream == mixer._field(id), "Wrong coat drawer source "+id)
	mixer.fx("desk_drawer")
	check(mixer.get_child(-1).position == Mixer.DRAWER, "Desk drawer emitter")
	mixer.sync({"cabinet":false})
	mixer.fx("file_drawer")
	check(mixer.get_child(-1).position == Mixer.FILES, "File drawer emitter")
	check(mixer.get_child(-1).stream == mixer._field("file_open"), "Cabinet must slide out")
	mixer.sync({"cabinet":true})
	mixer.fx("file_drawer")
	check(mixer.get_child(-1).stream == mixer._field("file_shut"), "Cabinet must slide in")
	mixer.fx("drawer")
	check(mixer.get_child(-1).position == Mixer.FILES, "Unseen drawer should close behind you")
	mixer.fx("archive_open")
	check(mixer.get_child(-1).position == Mixer.ARCHIVE, "Register drawer sounded in the wrong stack")
	mixer.fx("archive_close")
	check(mixer.get_child(-1).stream == mixer._field("file_shut"), "Register did not close")
	mixer.fx("silence")
	mixer._process(.75)
	check(mixer._duck < .001, "Ambience did not duck to silence")
	dialogue.prefs.subtitles = false
	var clues := 0
	for scene in script:
		for i in range(script[scene].size()):
			var cue = script[scene][i]
			if not cue.speaker.is_empty():
				continue
			var id: String = scene + "_" + str(i)
			if not ResourceLoader.exists(Mixer.take_path(id)):
				continue
			dialogue.enqueue(id, "", cue.text)
			dialogue.tick(2.)
			if id in RETURNS:
				check_return(dialogue, id, cue.text)
			check(captions[-1][1] == cue.text, "Audio clue lost with subtitles off " + id)
			dialogue.clear()
			clues += 1
	check(clues > 0, "No accessible sound clues")
	await process_frame
	await mixer.drain()
	mixer.queue_free()
	await process_frame
	check(AudioServer.bus_count == initial, "Mixer leaked buses")
	print("Sound captions with dialogue off ", clues)
	print("AUDIO QA  %d timed captions / %.2f s / %d failures" % [count, total, failed])
	quit(1 if failed else 0)
