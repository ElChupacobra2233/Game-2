extends SceneTree
## Check adaptive cues by advancing real seconds independently of simulated time.
## godot --headless --path game --script ../tools/audio/test_score.gd

const Mixer = preload("res://sound/sound.gd")
const Score = preload("res://sound/underscore.gd")
var failed := 0
var checks := 0

func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		push_error(what)
		failed += 1

func current(player: AudioStreamPlayer) -> String:
	if not player.playing or not player.stream:
		return ""
	return player.stream.resource_path.get_file().get_basename()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var initial := AudioServer.bus_count
	var mixer = Mixer.new()
	root.add_child(mixer)
	var score = mixer._score
	var theme: AudioStreamPlayer = score._score
	var revision: AudioStreamPlayer = score._accent
	var state := {"campaign":false, "chapter":2, "time":2470., "revisions":0, "danger":0.0}
	mixer.sync(state)
	score.tick(400., false)
	check(current(theme) == "", "Demo loaded a campaign cue")
	check(not mixer._tracks.has("rack"), "Demo loaded line equipment")
	state.campaign = true
	state.chapter = 1
	mixer.sync(state)
	score.tick(400., false)
	check(current(theme) == "", "Chapter one should keep the demo score")
	check(mixer._tracks.size() == 14, "Missing line room beds")
	state.listener_position = Vector3(3.71, 1.5, 6.05)
	state.patch = [1, 2, 3, 4, 5, 6]
	state.context = {"water":8.}
	mixer.sync(state)
	mixer._process(1.)
	mixer.fx("step")
	check(mixer._variant.has("runner"), "Feet missed the rack mat")
	check(mixer._tracks.rack.volume_linear > .22, "Loaded switchboard remained silent")
	check(mixer._tracks.threshold.volume_linear > .2, "Flood did not reach the sill")
	state.power = false
	mixer.sync(state)
	mixer._process(1.)
	check(mixer._tracks.inverter.volume_linear > .18, "Missing backup inverter")
	check(mixer._tracks.rack.volume_linear < .11, "Rack motor stayed at full speed")
	state.power = true
	state.listener_position = Vector3(0, 1.45, 1.71)
	state.context.water = 2.1
	mixer.sync(state)
	mixer._process(1.9)
	check(mixer._tracks.rack.volume_linear < .003, "Rack bled into the office")
	check(mixer._tracks.threshold.volume_linear < .003, "Water persisted after a retry")

	for chapter in range(2, 7):
		state.chapter = chapter
		mixer.sync(state)
		score.tick(20., true)
		check(current(theme) == "", "Cue over the phone")
		score.tick(2., false)
		check(current(theme) == "", "No space after dialogue")
		score.tick(11., false)
		check(current(theme) == "c%d" % chapter, "Missing chapter %d" % chapter)
		check(not theme.stream.loop and theme.bus == mixer._buses.weather, "Score bus or loop")
		score.tick(.30, true)
		check(theme.volume_linear < .045, "Speech duck too slow")
		score.tick(3., false)
		check(theme.volume_linear > .22, "Cue did not recover")
		theme.stop()
		mixer.sync(state)
		score.tick(48., false)
		check(current(theme) == "", "Chapter cue repeated")
		state.danger = .83
		mixer.sync(state)
		score.tick(.7, false)
		if chapter == 5:
			check(current(theme) == "", "Spoiled the warning")
		else:
			check(current(theme).begins_with("risk"), "Missing risk cue")
			check(theme.volume_linear < .16, "Risk cue drowns out the room")
		theme.stop()
		mixer.sync(state)
		score.tick(2.0, false)
		check(current(theme) == "", "Sustained risk repeated")
		state.danger = 0.2
		score.tick(.4, true)
		state.revisions += 1
		mixer.sync(state)
		score.tick(.8, false)
		check(current(revision) == "", "Musical response on the edit")
		score.tick(3., false)
		if chapter == 5:
			check(current(revision) == "", "Spoiled the knock")
		else:
			check(current(revision).begins_with("revision"), "Missing revision")
			check(revision.volume_linear < .09, "Edit louder than the source")
		revision.stop()
		mixer.sync(state)
		score.tick(.8, false)
		check(current(revision) == "", "Duplicate revision")
		state.revisions += 1
		mixer.sync(state)
		score.tick(5., false)
		check(current(revision) == "", "Second intervention got a second accent")
		score.tick(280., false)
		if chapter == 5:
			check(current(theme) == "", "Unwanted trace")
		else:
			check(current(theme).begins_with("trace"), "Missing memory cue")
		theme.stop()

	state.revisions += 1
	mixer.sync(state)
	score.tick(11., true)
	score.tick(1., false)
	check(current(revision) == "", "Stale revision after long call")
	for ending in Score.ENDINGS:
		state.ending_id = ending
		mixer.sync(state)
		score.tick(2.2, false)
		check(current(theme) == "ending_" + ending, "Wrong ending music " + ending)
		theme.stop()
		mixer.sync(state)
		score.tick(535., false)
		check(current(theme) == "", "Ending looped")

	state.ending_id = ""
	state.time = 2459.
	state.chapter = 2
	state.revisions = 0
	mixer.sync(state)
	score.tick(3., false)
	check(current(theme) == "c2", "Carried an ending across retry")
	state.title = true
	mixer.sync(state)
	check(current(theme) == "" and current(revision) == "", "Menu music overlap")
	state.title = false
	state.revisions = 3
	mixer.sync(state)
	score.tick(4., false)
	check(current(revision) == "", "Save restore sounded like a fresh change")
	mixer.fx("dial_key")
	check(mixer.get_child(-1).position == Mixer.BEIGE, "Physical dial button")
	for effect in Mixer.UTILITY:
		var before := mixer.get_child_count()
		mixer.fx(effect)
		check(mixer.get_child_count() == before + 1, "Missing " + effect)
		var at := Mixer.PATCH if effect.begins_with("patch") else Mixer.SELECTOR
		if effect.begins_with("brass_"): at=Mixer.DRAWER
		check(mixer.get_child(-1).position == at, "Wrong position " + effect)
	await process_frame
	await mixer.drain()
	mixer.queue_free()
	await process_frame
	check(AudioServer.bus_count == initial, "Leaked score bus")
	print("CAMPAIGN SCORE QA  %d checks / %d failures" % [checks, failed])
	quit(1 if failed else 0)
