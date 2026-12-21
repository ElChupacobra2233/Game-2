extends SceneTree
## Godot mix only, no microphone or game host. Run from game/ at real speed.
## godot --headless --max-fps 60 -s ../tools/audio/test_dispatch.gd

const Mixer = preload("res://sound/sound.gd")
const Dialogue = preload("res://dialogue.gd")
const GRIP := 1. / preload("res://desk/desk.gd").REACH_SPEED
const LOOPS := ["roof", "pane", "side", "wind"]
var mix := Mixer.new()
var dialogue := Dialogue.new()
var words := ""
var failures := 0
var taps := {}
var rate: float
var sheet: Dictionary
var streams := 0
var concurrent := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func caption(_who: String, text: String, _size: int) -> void:
	words = text

func _initialize() -> void:
	run.call_deferred()

func sample_players() -> void:
	var played := 0
	for player in mix.get_children():
		if (player is AudioStreamPlayer or player is AudioStreamPlayer3D) and player.playing:
			played += 1
	concurrent = maxi(concurrent, played)
	streams = maxi(streams, played)

func begin_capture() -> void:
	concurrent = 0
	# Clear at the same block boundary. Compare the close feed against the
	# actual sum before the limiter, including spatial effects and weather.
	AudioServer.lock()
	for tap in taps.values():
		tap.clear_buffer()
	AudioServer.unlock()

func wait_for(seconds: float) -> bool:
	var count := roundi(rate * seconds)
	var until := Time.get_ticks_msec() + roundi(15000 + 20000 * seconds)
	while taps.sum.get_frames_available() < count:
		sample_players()
		if Time.get_ticks_msec() > until:
			check(false, "Mixer stopped")
			return false
		await process_frame
	return true

func measure(label: String, first: float, last: float, voice: bool) -> void:
	if not await wait_for(last):
		return
	sample_players()
	for id in LOOPS:
		var track = mix._tracks[id]
		check(track.playing and track.stream.loop, "Wet weather stopped at " + label + " / " + id)
	var begin := roundi(rate * first)
	var end := roundi(rate * last)
	for tap in taps.values():
		check(tap.get_discarded_frames() == 0, "Dropped mix block " + label)
		if tap.get_frames_available() < end:
			check(false, "Bus clocks diverged " + label)
			return
	var summed: PackedVector2Array = taps.sum.get_buffer(end)
	var feed: PackedVector2Array = taps.speech.get_buffer(end)
	var master: PackedVector2Array = taps.output.get_buffer(end)
	var signal_energy := 0.
	var room_energy := 0.
	var peak := 0.
	for i in range(begin, end):
		signal_energy += feed[i].length_squared()
		room_energy += (summed[i] - feed[i]).length_squared()
		peak = maxf(peak, maxf(absf(master[i].x), absf(master[i].y)))
	var level := linear_to_db(sqrt(signal_energy/(2.*(end-begin))))
	var floor_db := linear_to_db(sqrt(room_energy/(2.*(end-begin))))
	check(peak > .002 and peak < .98, "Silent or clipped " + label)
	check(floor_db > -70., "Missing weather " + label)
	if voice:
		check(level > floor_db + 4., "Feed masked " + label)
	else:
		check(level < -60., "Previous speech carried into " + label)
	print("%-18s  feed %6.1f  rest %6.1f  peak %6.1f dBFS  %d streams" % [label, level, floor_db, linear_to_db(peak), concurrent])

func queue_line(scene: String, index: int) -> void:
	var line: Dictionary = sheet[scene][index]
	dialogue.enqueue(scene + "_" + str(index), line.speaker, line.text)

func run() -> void:
	var buses := AudioServer.bus_count
	var eye := Camera3D.new()
	root.add_child(eye)
	preload("res://duty/view.gd").seat(eye)
	eye.current = true
	root.add_child(mix)
	rate = AudioServer.get_mix_rate()
	sheet = JSON.parse_string(FileAccess.get_file_as_string("res://sim/lines.json"))
	dialogue.sound = mix
	dialogue.prefs = {"subtitles":true, "caption_size":23}
	dialogue.hud = self
	mix.levels(.86, .82, 1., 1.)
	mix.sync({"rain":1., "time":300.})
	var master_slot := AudioServer.get_bus_effect_count(0)
	for name in ["speech", "sum", "output"]:
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 7.
		var bus := 0 if name == "output" else mix._index("output" if name == "sum" else "speech")
		AudioServer.add_bus_effect(bus, tap, master_slot if bus == 0 else 0)
		taps[name] = tap
	begin_capture()
	await measure("desk", .35, 1.35, false)
	# Force all four uneven weather beds across a loop boundary together.
	for id in LOOPS:
		var track = mix._tracks[id]
		track.seek(track.stream.get_length() - .36)
	begin_capture()
	await measure("weather wrap", .19, .88, false)
	for id in LOOPS:
		var track = mix._tracks[id]
		check(track.get_playback_position() < track.stream.get_length() - .36, "Loop failed " + id)
	mix.sync({"rain":1., "time":302., "ringing":"red", "pending_red":"bus"})
	begin_capture()
	await measure("red bell", .15, .82, false)
	mix.fx("static")
	var noise = mix._tuning
	mix.fx("pickup", "red")
	mix.sync({"rain":1., "time":303., "receiver":"red"})
	check(not noise.playing and not is_instance_valid(mix._ringer), "Bell or tuning on pickup")
	queue_line("bus_river", 0)
	dialogue.gap = GRIP
	dialogue.tick(GRIP - .001)
	check(words.is_empty() and not mix._speech.playing, "First caption before grip")
	begin_capture()
	await wait_for(GRIP)
	dialogue.tick(.002)
	check(words == sheet.bus_river[0].text, "Missing crossing caption at grip")
	await measure("crossing + pickup", 0., 1.67, true)
	for trial in [["bus_river", 1, .13, 2.26], ["bus_present", 0, .1, 2.25],
			["bus_saved", 3, .23, 1.02], ["medic_blocked", 0, 1.19, 1.98],
			["medic_blocked", 1, .12, 2.47], ["medic_blocked", 4, 2.76, 3.99]]:
		dialogue.clear()
		queue_line(trial[0], trial[1])
		if trial[0] == "bus_river":
			mix.thunder_at(Vector3(-9.,5.41,-8.58))
		elif trial[0] == "bus_present":
			# Break in on Cal, switch sets and start to dial. The first key
			# must stop the dial tone. Do not let it ring through his name.
			mix.fx("hangup", "red")
			mix.fx("pickup", "beige")
			mix.sync({"time":309., "rain":1., "receiver":"beige"})
			mix.fx("dial")
			begin_capture()
			await measure("beige pickup", .12, .51, false)
			mix.fx("dial_2")
			check(not mix._dialtone.playing, "Tone stayed under the call")
			begin_capture()
			await wait_for(.58)
		elif trial[0] == "bus_saved":
			mix.fx("hangup", "beige")
			mix.sync({"time":315., "rain":1.})
			begin_capture()
			await wait_for(.58)
		elif trial[0] == "medic_blocked" and trial[1] == 0:
			mix.fx("pickup", "red")
			mix.sync({"time":320., "rain":1., "receiver":"red"})
			begin_capture()
			await wait_for(GRIP)
		begin_capture()
		dialogue.tick(.01)
		var id: String = dialogue.current.id
		check(mix._speech.stream.resource_path == Mixer.take_path(id), "Old feed survived " + id)
		await measure(id, trial[2], trial[3], true)
	dialogue.clear()
	mix.fx("hangup", "red")
	mix.reset_timeline()
	mix.sync({"time":325., "rain":1., "power":false})
	begin_capture()
	await measure("power lost", .55, 1.5, false)
	await mix.drain()
	AudioServer.remove_bus_effect(0, master_slot)
	mix.queue_free()
	await process_frame
	check(AudioServer.bus_count == buses, "Mix leaked a bus")
	print("DISPATCH QA  %d concurrent streams observed / %d failures" % [streams, failures])
	quit(1 if failures else 0)
